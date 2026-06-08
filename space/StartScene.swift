import SpriteKit

class StartScene: SKScene {
    override func didMove(to view: SKView) {
        
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            let location = t.location(in: self)
            let node = self.atPoint(location)

            if node.name == "StartButton" {
                loadGameScene()
            }
        }
    }
    
    
    func loadGameScene() {
        if let scene = SKScene(fileNamed: "GameScene") {
            // Set the scale mode to scale to fit the window
            scene.scaleMode = .aspectFill
            
            // Present the scene
            view?.presentScene(scene)
        }
    }
    
    
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            
        }
    }
    
    override func update(_ currentTime: TimeInterval) {
        
    }
}
