import SpriteKit
import AVFoundation

class GameScene: SKScene, SKPhysicsContactDelegate {
    var player: SKSpriteNode!
    var playerIsAlive = true
    
    let tapDistance = 40.0
    var isFollowing = true
    
    let noCategory: UInt32 = 0
    let playerCategory: UInt32 = 0b1 << 1
    let laserCategory: UInt32 = 0b1 << 2
    let enemyCategory: UInt32 = 0b1 << 3
    let itemCategory: UInt32 = 0b1 << 4
    
    var score = 0
    var scoreLabel = SKLabelNode(text: "Score: 0")
    
    var running = true
    
    // Difficulty options
    var fireDelay = 0.5
    var enemyDelay = 1.3
    var powerupDelay = 4.0
    var enemySpeed = 250.0
    var defaultEnemySpeed = 250.0
    
    var playSounds = true // (for debugging so my ears don't get blown out)
    var laserSound: SKAction!
    var explosionSound: SKAction!
    
    
    // powerup variables
    var blind = false
    var blindTime = 0.0
    var defaultBlindTime = 4.0 // how long the blind powerup lasts
    var badPowerupRate = 11.0
    var lastTime = 0.0
    var enemySpeedMultiplier = 2.0
    
    override func didMove(to view: SKView) {
        // Setting the physics delegate
        self.physicsWorld.contactDelegate = self
        
        addPlayer()
        setScoreLabel()
        
        startLaserSpawning()
        startEnemySpawning()
        startItemSpawning()
        startStarryBackground()
        startBadPowerups()
        
        loadSounds()
    }
    
    func loadSounds() {
        do {
            let sounds: [String] = ["explosion","laser"]
            for sound in sounds {
                let path:String = Bundle.main.path(forResource: sound, ofType: "wav")!
                let url:URL = URL(fileURLWithPath: path)
                let player:AVAudioPlayer = try AVAudioPlayer(contentsOf: url)
                player.prepareToPlay()
            }
        } catch {
            print("ERROR: problem loading sounds into AVAudioPlayer")
        }
        
        laserSound = SKAction.playSoundFileNamed("laser", waitForCompletion: false)
        explosionSound = SKAction.playSoundFileNamed("explosion", waitForCompletion: false)
    }
    
    
    
    func addPlayer() {
        self.player = self.childNode(withName: "player") as? SKSpriteNode
        
        player.physicsBody?.categoryBitMask = playerCategory
        player.physicsBody?.contactTestBitMask = itemCategory | enemyCategory
        player.physicsBody?.collisionBitMask = noCategory
        player.position.x = 0
        player.position.y = 0
        
        self.player?.alpha = 1.0
    }
    
    func setScoreLabel() {
        scoreLabel.lineBreakMode = .byWordWrapping
        scoreLabel.fontName = "Papyrus"
        scoreLabel.zPosition = 3
        scoreLabel.xScale = 1.3
        
        scoreLabel.name = "score"
        
        scoreLabel.position = CGPoint(x: 0, y: -600) // (0,0) at CENTER of screen!
        scoreLabel.fontColor = .white
        scoreLabel.fontSize = 128
        self.addChild(scoreLabel)
    }
    
    func resetScoreLabel() {
        scoreLabel.text = "Score: 0"
        scoreLabel.position = CGPoint(x: 0, y: -600) // (0,0) at CENTER of screen!
        scoreLabel.fontColor = .white
        scoreLabel.fontSize = 128
        score = 0
    }
    
    func startLaserSpawning() {
        let spawnLaserSequence = SKAction.repeatForever(
            SKAction.sequence([
                SKAction.run(self.spawnLaser),
                SKAction.wait(forDuration: fireDelay)
            ])
        )
        self.run(spawnLaserSequence)
    }
    
    func startEnemySpawning() {
        let spawnEnemySequence = SKAction.repeatForever(
            SKAction.sequence([
                SKAction.run(self.spawnEnemy),
                SKAction.wait(forDuration: enemyDelay)
            ])
        )
        self.run(spawnEnemySequence)
    }
    
    func startItemSpawning() {
        let spawnPowerupSequence = SKAction.repeatForever(
            SKAction.sequence([
                SKAction.run(self.spawnGoodPowerup),
//                SKAction.run(self.spawnBadPowerup),
                SKAction.wait(forDuration: powerupDelay)
            ])
        )
        self.run(spawnPowerupSequence)
    }
    
    
    func startStarryBackground() {
        // Get a reference to the stars particle emitter and tell it
        // to start before the game starts
        let starryEmitter = self.childNode(withName: "emitter") as! SKEmitterNode
        starryEmitter.advanceSimulationTime(15)
    }
    
    func startBadPowerups() {
        let badPowerupSequence = SKAction.repeatForever(
            SKAction.sequence([
                SKAction.wait(forDuration: badPowerupRate),
                SKAction.run(self.activateBadPowerup)
            ])
        )
        self.run(badPowerupSequence)
    }
    
    
    func didBegin(_ contact: SKPhysicsContact) {
        guard let contactA: UInt32 = contact.bodyA.node?.physicsBody?.categoryBitMask else {
            return
        }
        guard let contactB: UInt32 = contact.bodyB.node?.physicsBody?.categoryBitMask else {
            return
        }
        
        if contact.bodyA.node?.parent == nil || contact.bodyB.node?.parent == nil {
            return
        }
        
        if contactA == playerCategory || contactB == playerCategory {
            // Determine which is not the player
            guard let otherNode:SKNode = (contactA == playerCategory) ?
                    contact.bodyB.node : contact.bodyA.node else {
                return
            }
            
            if playerIsAlive {
                self.playerDidCollide(with: otherNode)
            }
        } else {
            // If neither is the player, the only other thing it could be
            // is enemy vs laser. Update the score and remove them both.
            addScore(1)
            
            explode(contact.bodyA.node)
            
            contact.bodyA.node?.removeFromParent()
            contact.bodyB.node?.removeFromParent()
        }
    }
    
    func addScore(_ amount: Int) {
        score += amount
        self.scoreLabel.text = "Score: \(score)"
    }
    
    // Make a separate function to handle different player contact interactions
    func playerDidCollide(with other: SKNode) {
        // Guard against erroneous score updates, trying to remove the
        // same node twice, etc. See the CAUTION note below…
        if other.parent == nil {
            return
        }
        
        let otherCategory = other.physicsBody?.categoryBitMask
        if otherCategory == self.itemCategory {
            if other.name == "powerupGood" {
                activateGoodPowerup()
            } else {
                activateBadPowerup()
            }
            
            other.removeFromParent()
        }
        
        else if otherCategory == self.enemyCategory {
            // remove enemy
            other.removeFromParent()
            
            // Ooops, we died ☹
            self.player?.alpha = 0.0
            playerIsAlive = false
            
            self.scene?.removeAllActions()
            explode(self.player)
            
            let endSequence = SKAction.sequence([
                SKAction.wait(forDuration: 1.0),
                SKAction.run(endGame)
            ])
            self.run(endSequence)
        }
    }
    
    
    
    func endGame() {
        scoreLabel.numberOfLines = 3
        scoreLabel.text = "Oh no! You lost!\nFinal score: \(score)\nTap to restart"
        scoreLabel.horizontalAlignmentMode = .center
        
        scoreLabel.position = CGPoint(x: 0, y: 0)
        scoreLabel.fontColor = .white
        scoreLabel.fontSize = 50
        
        running = false
        enemySpeed = defaultEnemySpeed
        self.scene?.view?.isPaused = true
    }
    
    
    func restartGame() {
        addPlayer()
        resetScoreLabel()
        resetChildren()
            
        playerIsAlive = true
        running = true
        blind = false
        blindTime = 0.0
        self.scene?.view?.isPaused = false
    }
    
    func resetChildren() {
        // removing enemies, lasers, and powerups
        self.scene?.enumerateChildNodes(withName: "powerupGood") { child, _ in
            child.removeFromParent()
        }
        
        self.scene?.enumerateChildNodes(withName: "powerupBad") { child, _ in
            child.removeFromParent()
        }
        
        self.scene?.enumerateChildNodes(withName: "enemy") { child, _ in
            child.removeFromParent()
        }
        
        self.scene?.enumerateChildNodes(withName: "laser") { child, _ in
            child.removeFromParent()
        }
        
        self.scene?.enumerateChildNodes(withName: "hitMessage") { child, _ in
            child.removeFromParent()
        }
        
        self.removeAllActions()
        
        startLaserSpawning()
        startEnemySpawning()
        startItemSpawning()
        startBadPowerups()
//        startStarryBackground()
    }
    
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            // move the spaceship to the point represented by the touch
            isFollowing = false
            let loc = t.location(in: self)
            
            let dist = dist(self.player.position.x, self.player.position.y, loc.x, loc.y)
            
            if dist <= tapDistance {
                self.player.position = loc
                isFollowing = true
            }
            
            if !running {
                restartGame()
            }
        }
    }
    
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            // move the spaceship to the point represented by the touch
            
            let loc = t.location(in: self)
            
            if isFollowing {
                self.player.position = loc
            }
        }
    }

    
    
    override func update(_ currentTime: TimeInterval) {
        let deltaTime = currentTime - lastTime
        lastTime = currentTime
        
        if blind {
            if blindTime >= deltaTime {
                blindTime -= deltaTime
            } else {
                blindTime = 0.0
            }
        }
        
        // Remove nodes no longer on screen
        for child in self.children {
            // Don't remove the emitter particles though
            if let child = child as? SKSpriteNode {
                // if it's off the screen, remove it (enemy, laser)
                if !child.intersects(self) {
                    if child.name == "enemy" {
                        addScore(-1)
                    }
                    child.removeFromParent()
                }
            }
        }
        
        
        // slowly increasing enemy speed over time
        enemySpeed += 0.4
    }
    
    
    
    func spawnLaser() {
        if let laserScene = SKScene(fileNamed: "Laser") {
            if let laser = laserScene.childNode(withName: "laser") {
                laser.physicsBody?.categoryBitMask = laserCategory
                laser.physicsBody?.contactTestBitMask = enemyCategory
                laser.physicsBody?.collisionBitMask = noCategory
                
                
                // change postion to same as ship
                // change parentage (from 'Laser.sks' Scene to this GameScene
                laser.move(toParent: self)
                laser.position = player.position
                
                let laserFadeAction = SKAction.repeatForever(
                    SKAction.sequence([
                        SKAction.fadeOut(withDuration: 0.1),
                        SKAction.fadeIn(withDuration: 0.1),
                    ])
                )
                laser.run(laserFadeAction)
                
                // allows for animations to run
                laser.isPaused = false
            }
        }
        
        
        if playSounds {
            self.run(laserSound)
        }
    }
    
    func spawnEnemy() {
        if let enemyScene = SKScene(fileNamed: "Enemy") {
            if let enemy = enemyScene.childNode(withName: "enemy") {
                enemy.physicsBody?.categoryBitMask = enemyCategory
                enemy.physicsBody?.contactTestBitMask = laserCategory | playerCategory
                enemy.physicsBody?.collisionBitMask = noCategory
                
                
                // change postion to same as ship
                // change parentage (from 'Enemy.sks' Scene to this GameScene
                enemy.move(toParent: self)
                enemy.position = CGPoint(x: Double.random(in:-(self.size.width / 2)..<(self.size.width / 2)), y: self.size.height / 2)
                
                var relativePos = CGVector(dx: player.position.x - enemy.position.x, dy: player.position.y - enemy.position.y)
                relativePos.dx += Double.random(in: -30..<30)
                relativePos.dy += Double.random(in: -30..<30)
                
                let length = sqrt(pow(relativePos.dx, 2) + pow(relativePos.dy, 2))
                relativePos.dx /= length
                relativePos.dy /= length
                enemy.physicsBody?.velocity = CGVector(dx: relativePos.dx * enemySpeed, dy: relativePos.dy * enemySpeed)
                
                // if blind, fade the enemy out
                if blind {
                    hideNodeWhileBlind(enemy)
                }
                
                let spin = SKAction.repeatForever(SKAction.rotate(byAngle: CGFloat.pi, duration: 1))
                enemy.run(spin)
                
                enemy.isPaused = false
            }
        }
    }
    
    func spawnGoodPowerup() {
        if let powerupScene = SKScene(fileNamed: "Powerup") {
            if let powerup = powerupScene.childNode(withName: "powerupGood") {
                powerup.physicsBody?.categoryBitMask = itemCategory
                powerup.physicsBody?.contactTestBitMask = playerCategory
                powerup.physicsBody?.collisionBitMask = noCategory
                
                let velocityX = CGFloat.random(in: -100...100)
                let sign = velocityX / abs(velocityX)
                
                // change postion to same as ship
                // change parentage (from 'Powerup.sks' Scene to this GameScene
                powerup.move(toParent: self)
                powerup.position = CGPoint(x: -sign * (self.size.width / 2), y: Double.random(in:0..<self.size.height / 2))
                powerup.physicsBody?.velocity.dx = velocityX
                
                // if blind, fade the enemy out
                if blind {
                    hideNodeWhileBlind(powerup)
                }
                powerup.isPaused = false
            }
        }
    }
    
    func spawnBadPowerup() {
        if let powerupScene = SKScene(fileNamed: "Powerup") {
            if let powerup = powerupScene.childNode(withName: "powerupBad") {
                powerup.physicsBody?.categoryBitMask = itemCategory
                powerup.physicsBody?.contactTestBitMask = playerCategory
                powerup.physicsBody?.collisionBitMask = noCategory
                
                let velocityX = CGFloat.random(in: -100...100)
                let sign = velocityX / abs(velocityX)
                
                // change postion to same as ship
                // change parentage (from 'Powerup.sks' Scene to this GameScene
                powerup.move(toParent: self)
                powerup.position = CGPoint(x: -sign * (self.size.width / 2), y: Double.random(in:0..<self.size.height / 2))
                powerup.physicsBody?.velocity.dx = velocityX
                
                // if blind, fade the enemy out
                if blind {
                    hideNodeWhileBlind(powerup)
                }
                powerup.isPaused = false
            }
        }
    }
    
    
    func dist(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat) -> CGFloat {
        return sqrt(pow(x1 - x2, 2) + pow(y1 - y2, 2))
    }
    
    
    func explode(_ node: SKNode?) {
        if node == nil {
            return
        }
        
        if let explosionScene = SKScene(fileNamed: "Explosion") {
            if let explosion = explosionScene.childNode(withName: "explosion") {
                explosion.position.x = node!.position.x
                explosion.position.y = node!.position.y
                
                let explosionHideAction = SKAction.sequence([
                    SKAction.wait(forDuration: 0.1),
                    SKAction.fadeOut(withDuration: 0.3),
                    SKAction.run(explosion.removeFromParent)
                ])
                
                explosion.move(toParent: self)
                explosion.run(explosionHideAction)
                
                explosion.isPaused = false
                
                if playSounds {
                    self.run(explosionSound)
                }
                
                hitMessage(node!)
            }
        }
    }
    
    
    func hitMessage(_ node: SKNode!) {
        let slidingMessage = SKLabelNode(text: "Hit!")
        
        slidingMessage.fontName = "Papyrus"
        slidingMessage.zPosition = -1
        slidingMessage.fontColor = .white
        slidingMessage.fontSize = 80
        slidingMessage.xScale = 1.5
        slidingMessage.name = "hitMessage"

        slidingMessage.position = CGPoint(x: node.position.x, y: node.position.y)
        
        let slideUpSequence = SKAction.repeatForever(SKAction.move(by: CGVector(dx: 0, dy: 20), duration: 0.1))
        let fadeSequence = SKAction.repeatForever(SKAction.fadeAlpha(by: -0.05, duration: 0.05))
        
        slidingMessage.run(slideUpSequence)
        slidingMessage.run(fadeSequence)
        slidingMessage.isPaused = false
        self.addChild(slidingMessage)
    }
    
    
    
    func hideNodeWhileBlind(_ node: SKNode!) {
        if node.name != "player" && node.name != "emitter" && node.name != "laser" {
            if blindTime > defaultBlindTime {
                let blindness = SKAction.sequence([
                    SKAction.fadeOut(withDuration: blindTime - defaultBlindTime),
                    SKAction.wait(forDuration: blindTime - 1.0),
                    SKAction.fadeIn(withDuration: 1),
                ])
                node.run(blindness)
            } else {
                let blindness = SKAction.sequence([
                    SKAction.fadeAlpha(to: 0, duration: 0),
                    SKAction.wait(forDuration: blindTime - 1.0),
                    SKAction.fadeIn(withDuration: 1),
                ])
                node.run(blindness)
            }
        }
    }
    
    
    
    func activateGoodPowerup() {
        let powerups: [() -> ()] = [fastFiring]
        
        powerups[Int.random(in: 0..<powerups.count)]()
    }
    
    func activateBadPowerup() {
        let powerups: [() -> ()] = [spawnManyEnemies, blindness, fastEnemies]
        
        for _ in 0..<Int.random(in: 1...2) {
            powerups[Int.random(in: 0..<powerups.count)]()
        }
    }
    
    
    // Powerup effects
    // Good
    func fastFiring() {
        let fastFiring = SKAction.repeat(SKAction.sequence([
            SKAction.run(self.spawnLaser),
            SKAction.wait(forDuration: 0.1)
        ]), count: 50)
        self.run(fastFiring)
    }
    
    

    // Bad
    func spawnManyEnemies() {
        let moreEnemies = SKAction.repeat(SKAction.sequence([
            SKAction.run(self.spawnEnemy),
            SKAction.wait(forDuration: 0.05)
        ]), count: 13)
        self.run(moreEnemies)
    }
    
    func blindness() {
        let blindness = SKAction.sequence([
            SKAction.fadeOut(withDuration: 1),
            SKAction.wait(forDuration: defaultBlindTime),
            SKAction.fadeIn(withDuration: 1),
        ])
        
        
        blind = true
        let fadeControlAction = SKAction.sequence([
            SKAction.wait(forDuration: defaultBlindTime),
            SKAction.run({ self.blind = false }),
            SKAction.run({ self.enumerateChildNodes(withName: "*") { child, _ in
                    if child.name != "laser" {
                        child.alpha = 1
                    }
                }
            })
        ])
        self.run(fadeControlAction)
        
        
        
        for child in self.children {
            if child.name != "player" && child.name != "emitter" && child.name != "laser" && child.name != "score" {
                child.run(blindness)
            }
        }
    }
    
    func fastEnemies() {
        // speeding up new enemies
        let initialSpeed = enemySpeed
        let fasterEnemies = SKAction.sequence([
            SKAction.run({ self.enemySpeed *= self.enemySpeedMultiplier }),
            SKAction.wait(forDuration: 5.5),
            SKAction.run({ self.enemySpeed = initialSpeed })
        ])
        self.run(fasterEnemies)
        
        // speeding up current enemies
        self.enumerateChildNodes(withName: "enemy") { child, _ in
            child.physicsBody?.velocity.dx *= self.enemySpeedMultiplier
            child.physicsBody?.velocity.dy *= self.enemySpeedMultiplier
        }
    }
}
