//
//  ContentView.swift
//  SpaceshipGame
//
//  Created by Zakir Hossain on 10/27/25.
//

import SwiftUI
import Combine

struct ContentView: View {
    // Screen size captured from GeometryReader
    @State private var screenSize: CGSize = .zero

    // Initial spaceship position: Placed near the bottom of the screen (set once screenSize is known).
    @State private var spaceshipPosition = CGPoint.zero
    
    // Arrays to store Meteors and Bullets currently on screen
    @State private var meteors: [Meteor] = []
    @State private var bullets: [Bullet] = []
    
    // Game status variables
    @State private var score = 0
    @State private var gameOver = false
    @State private var isGameStarted = false
    
    // Timers for movement update and meteors spawning
    @State private var movementTimer = Timer.publish(every: 0.02, on: .main, in: .common)
    @State private var spawnTimer = Timer.publish(every: 1.0, on: .main, in: .common)
    @State private var movementCancellable: Cancellable?
    @State private var spawnCancellable: Cancellable?
    
    // Joystick Variables
    @State private var joystickOffset = CGSize.zero
    @State private var joystickSize: CGFloat = 100
    @State private var knobSize: CGFloat = 50
    
    // Image resources used in the game (provide your own asset)
    let spaceshipImageName = "spaceship"
    let meteorImageName = "meteor"
    let bulletImageName = "bullet"

    // Visual constants
    private let shipSize: CGFloat = 50
    
    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack {
                // Mark - Background
                Color.black.edgesIgnoringSafeArea(.all)
                
                // Spaceship
                Image(spaceshipImageName)
                    .resizable()
                    .frame(width: shipSize, height: shipSize)
                    .position(spaceshipPosition)
                    .onChange(of: joystickOffset) { _, newValue in
                        // Update spaceship position based on joystick
                        let speed: CGFloat = 5
                        let dx = newValue.width / ((joystickSize - knobSize) / 2) * speed
                        let dy = newValue.height / ((joystickSize - knobSize) / 2) * speed
                        let halfShip = shipSize / 2
                        let newX = max(halfShip, min(size.width - halfShip, spaceshipPosition.x + dx))
                        let newY = max(halfShip, min(size.height - halfShip, spaceshipPosition.y + dy))
                        spaceshipPosition = CGPoint(x: newX, y: newY)
                    }
                
                //Meteors
                ForEach(meteors) { meteor in
                    Image(meteor.imageName)
                        .resizable()
                        .frame(width: meteor.size, height: meteor.size)
                        .position(meteor.position)
                    
                }
                //Bullets
                ForEach(bullets) { bullet in
                    Image(bullet.imageName)
                        .resizable()
                        .frame(width: bullet.size, height: bullet.size)
                        .position(bullet.position)
                }
                VStack {
                    HStack {
                        Text("score: \(score)")
                            .foregroundColor(.white)
                            .font(.title)
                            .padding(.leading, 20)
                        Spacer()
                    }
                    Spacer()
                }
                // Start Screen
                if !isGameStarted && !gameOver {
                    VStack {
                        Text("SpaceShip Game")
                            .font(.largeTitle)
                            .foregroundColor(.white)
                            .padding()
                        
                        Text("Tap the button to Start")
                            .foregroundColor(.white)
                            .padding(.bottom, 20)
                        
                        Button {
                            startGame()
                        } label: {
                            Text("START")
                                .font(.headline)
                                .padding()
                                .background(Color.green)
                                .cornerRadius(8)
                                .foregroundColor(.black)
                            
                        }
                    }
                }
                
                // Gameover Screen
                if gameOver {
                    VStack {
                        Text("Game Over")
                            .font(.largeTitle)
                            .foregroundColor(.red)
                        
                        Text("Final Score \(score)")
                            .foregroundColor(.white)
                            .font(.title)
                            .padding()
                        
                        Button {
                            resetGame()
                        } label: {
                            Text("Play Again")
                                .font(.headline)
                                .padding()
                                .background(Color.white)
                                .cornerRadius(8)
                                .foregroundColor(.black)
                        }
                    }
                }
                // Joystick and FIRE Button (shown only during game play)
                if isGameStarted && !gameOver {
                    VStack {
                        Spacer()
                        
                        HStack {
                            // Joystick (bottom-left)
                            
                            JoystickView(joystickOffset: $joystickOffset, joystickSize: joystickSize, knobSize: knobSize)
                                .padding(.leading, 20)
                            
                            Spacer()
                            
                            //FIRE Button (bottom-right)
                            Button {
                                shootBullet()
                            } label: {
                                Text("FIRE")
                                    .font(.headline)
                                    .padding()
                                    .background(Color.red)
                                    .cornerRadius(8)
                                    .foregroundColor(.white)
                            }
                            .padding(.trailing, 20)
                        }
                        .padding(.bottom, 40)
                    }
                }
            }
            .onChange(of: size) { _, newSize in
                // Update screen size and ensure spaceship has a valid position within bounds
                let firstSet = screenSize == .zero
                screenSize = newSize
                if firstSet || spaceshipPosition == .zero {
                    spaceshipPosition = CGPoint(x: newSize.width / 2, y: max(shipSize / 2, newSize.height - 100))
                } else {
                    // Clamp current position to new bounds on rotation/resize
                    let halfShip = shipSize / 2
                    let clampedX = max(halfShip, min(newSize.width - halfShip, spaceshipPosition.x))
                    let clampedY = max(halfShip, min(newSize.height - halfShip, spaceshipPosition.y))
                    spaceshipPosition = CGPoint(x: clampedX, y: clampedY)
                }
            }
            .onAppear {
                // Initialize from geometry on first appear
                if screenSize == .zero {
                    screenSize = size
                    spaceshipPosition = CGPoint(x: size.width / 2, y: max(shipSize / 2, size.height - 100))
                }
            }
        }
    }
    
    // MARK: - Game Control
    
    private func startGame() {
        guard !isGameStarted else { return }
        isGameStarted = true
        gameOver = false
        score = 0
        meteors.removeAll()
        bullets.removeAll()
        
        // Start timers
        movementTimer = Timer.publish(every: 0.016, on: .main, in: .common) // ~60 FPS
        spawnTimer = Timer.publish(every: 1.0, on: .main, in: .common)
        
        // Movement tick
        movementCancellable = movementTimer.autoconnect().sink { _ in
            tick()
        }
        // Spawn tick
        spawnCancellable = spawnTimer.autoconnect().sink { _ in
            spawnMeteor()
        }
    }
    
    private func resetGame() {
        // Stop timers
        movementCancellable?.cancel()
        spawnCancellable?.cancel()
        movementCancellable = nil
        spawnCancellable = nil
        
        // Reset state
        isGameStarted = false
        gameOver = false
        score = 0
        meteors.removeAll()
        bullets.removeAll()
        joystickOffset = .zero
        if screenSize != .zero {
            spaceshipPosition = CGPoint(x: screenSize.width / 2, y: max(shipSize / 2, screenSize.height - 100))
        } else {
            spaceshipPosition = .zero
        }
    }
    
    private func endGame() {
        gameOver = true
        isGameStarted = false
        movementCancellable?.cancel()
        spawnCancellable?.cancel()
        movementCancellable = nil
        spawnCancellable = nil
    }
    
    // MARK: - Actions
    
    private func shootBullet() {
        guard isGameStarted && !gameOver else { return }
        let bulletSize: CGFloat = 12
        let speed: CGFloat = 8
        let start = CGPoint(x: spaceshipPosition.x, y: spaceshipPosition.y - 30)
        let bullet = Bullet(position: start, speed: speed, size: bulletSize, imageName: bulletImageName)
        bullets.append(bullet)
    }
    
    private func spawnMeteor() {
        guard isGameStarted && !gameOver else { return }
        guard screenSize != .zero else { return }
        let size = screenSize
        let meteorSize = CGFloat(Int.random(in: 30...60))
        let x = CGFloat.random(in: meteorSize/2...(size.width - meteorSize/2))
        let start = CGPoint(x: x, y: -meteorSize)
        let speed = CGFloat.random(in: 2...4)
        let meteor = Meteor(position: start, speed: speed, size: meteorSize, imageName: meteorImageName)
        meteors.append(meteor)
    }
    
    // MARK: - Game Loop
    
    private func tick() {
        guard screenSize != .zero else { return }
        let size = screenSize
        
        // Move bullets up
        for i in bullets.indices {
            bullets[i].position.y -= bullets[i].speed
        }
        // Remove off-screen bullets
        bullets.removeAll { $0.position.y + $0.size/2 < 0 }
        
        // Move meteors down
        for i in meteors.indices {
            meteors[i].position.y += meteors[i].speed
        }
        // Remove off-screen meteors
        meteors.removeAll { $0.position.y - $0.size/2 > size.height }
        
        // Collisions: bullet vs meteor
        var bulletsToRemove = Set<UUID>()
        var meteorsToRemove = Set<UUID>()
        
        for bullet in bullets {
            for meteor in meteors {
                if intersects(bullet: bullet, meteor: meteor) {
                    bulletsToRemove.insert(bullet.id)
                    meteorsToRemove.insert(meteor.id)
                    score += 1
                }
            }
        }
        if !bulletsToRemove.isEmpty {
            bullets.removeAll { bulletsToRemove.contains($0.id) }
        }
        if !meteorsToRemove.isEmpty {
            meteors.removeAll { meteorsToRemove.contains($0.id) }
        }
        
        // Collision: meteor vs spaceship -> game over
        for meteor in meteors {
            if intersects(spaceshipAt: spaceshipPosition, shipSize: shipSize, meteor: meteor) {
                endGame()
                break
            }
        }
    }
    
    // MARK: - Collision Helpers
    
    private func intersects(bullet: Bullet, meteor: Meteor) -> Bool {
        let dx = bullet.position.x - meteor.position.x
        let dy = bullet.position.y - meteor.position.y
        let distance = sqrt(dx*dx + dy*dy)
        let rSum = bullet.size/2 + meteor.size/2
        return distance <= rSum
    }
    
    private func intersects(spaceshipAt point: CGPoint, shipSize: CGFloat, meteor: Meteor) -> Bool {
        let dx = point.x - meteor.position.x
        let dy = point.y - meteor.position.y
        let distance = sqrt(dx*dx + dy*dy)
        let rSum = shipSize/2 + meteor.size/2
        return distance <= rSum
    }
}

#Preview {
    ContentView()
}

// MARK: Meteor Model

struct Meteor: Identifiable {
    let id = UUID()
    var position: CGPoint
    var speed: CGFloat
    var size: CGFloat
    var imageName: String
}


// MARK: Bullet Model

struct Bullet: Identifiable {
    let id = UUID()
    var position: CGPoint
    var speed: CGFloat
    var size: CGFloat
    var imageName: String
}


// Joystick

struct JoystickView: View {
    @Binding var joystickOffset: CGSize
    let joystickSize: CGFloat
    let knobSize: CGFloat

    var body: some View {
        ZStack {
            // Outer Circle background with semi transparency
            Circle()
                .fill(Color.gray.opacity(0.3))
                .frame(width: joystickSize, height: joystickSize)
            
            // Inner draggable knob
            Circle()
                .fill(Color.gray)
                .frame(width: knobSize, height: knobSize)
                .offset(x: joystickOffset.width, y: joystickOffset.height)
                .gesture(
                    DragGesture()
                        .onChanged { value in
                            // Calculate the maximum distance the knob can travel from the center
                            let radius = (joystickSize - knobSize) / 2
                            let translation = value.translation
                            let distance = sqrt(translation.width * translation.width + translation.height * translation.height)
                            let angle = atan2(translation.height, translation.width)
                            
                            // If the drag distance is within the joystick radius,
                            // the knob moves freely. Otherwise, clamp it on the radius.
                            if distance <= radius {
                                joystickOffset = translation
                            } else {
                                joystickOffset = CGSize(width: cos(angle) * radius, height: sin(angle) * radius)
                            }
                        }
                        .onEnded { _ in
                            // When user lifts their finger, snap the knob back to the center.
                            withAnimation {
                                joystickOffset = .zero
                            }
                        }
                )
        }
    }
}
