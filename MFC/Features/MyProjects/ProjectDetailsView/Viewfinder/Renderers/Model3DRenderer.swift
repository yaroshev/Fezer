import UIKit
import SceneKit
import ModelIO
import SceneKit.ModelIO

/// Renders 3D model files into the `ViewfinderView`.
final class Model3DRenderer: BaseRenderer {
    
    // MARK: - Properties
    private var sceneView: SCNView?
    
    // MARK: - Configuration
    private struct Configuration {
        static let ambientLightIntensity: CGFloat = 1000
        static let directionalLightIntensity: CGFloat = 800
        static let cameraDistance: Float = 5.0
    }
    
    // MARK: - ViewfinderRenderer Implementation
    override func render(in view: ScrollableViewfinder, with file: ProjectFile, completion: @escaping (RendererState) -> Void) {
        super.render(in: view, with: file) { _ in }
        
        guard file.type == .model3D else {
            updateState(.error("Invalid file type for 3D model renderer"))
            completion(.error("Invalid file type for 3D model renderer"))
            return
        }
        
        log("Starting 3D model render for: \(file.fileName)")
        
        // Configure viewfinder for 3D models
        view.fitMode = .contain
        
        // Create and configure SceneKit view
        let scnView = SCNView()
        scnView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        scnView.backgroundColor = .systemBackground
        scnView.allowsCameraControl = true
        scnView.defaultCameraController.maximumVerticalAngle = 180
        scnView.defaultCameraController.minimumVerticalAngle = -180
        scnView.defaultCameraController.inertiaEnabled = true
        
        // Configure rendering options for better performance
        scnView.antialiasingMode = .multisampling4X
        scnView.isJitteringEnabled = true
        
        view.displayContent(scnView)
        self.sceneView = scnView
        
        // Load 3D model
        load3DModel(from: file.url, completion: completion)
    }
    
    override func cleanUp() {
        log("Cleaning up 3D model renderer")
        sceneView?.scene = nil
        sceneView?.removeFromSuperview()
        sceneView = nil
        super.cleanUp()
    }
    
    override func updateConfiguration() {
        // Re-enable user interaction when 3D view is cleaned up
        container?.isUserInteractionEnabled = true
    }
    
    // MARK: - 3D Model Loading
    private func load3DModel(from url: URL, completion: @escaping (RendererState) -> Void) {
        executeOnBackgroundQueue { [weak self] in
            guard let self = self else { return }
            
            // Check if file exists and is accessible
            guard FileManager.default.fileExists(atPath: url.path) else {
                self.executeOnMainQueue {
                    self.updateState(.error("3D model file not found"))
                    completion(.error("3D model file not found"))
                }
                return
            }
            
            // Create scene
            let scene = SCNScene()
            
            // Attempt to load using ModelIO first for wide format support
            var modelLoaded = false
            
            do {
                let asset = MDLAsset(url: url)
                let objScene = SCNScene(mdlAsset: asset)
                
                if !objScene.rootNode.childNodes.isEmpty {
                    for child in objScene.rootNode.childNodes {
                        scene.rootNode.addChildNode(child)
                    }
                    modelLoaded = true
                    self.log("Loaded 3D model using ModelIO")
                }
            } catch {
                self.log("ModelIO loading failed: \(error.localizedDescription)", level: .warning)
            }
            
            // Fallback to direct SceneKit loading
            if !modelLoaded {
                do {
                    let fallbackScene = try SCNScene(url: url, options: nil)
                    for child in fallbackScene.rootNode.childNodes {
                        scene.rootNode.addChildNode(child)
                    }
                    modelLoaded = true
                    self.log("Loaded 3D model using SceneKit fallback")
                } catch {
                    self.log("SceneKit fallback loading failed: \(error.localizedDescription)", level: .warning)
                }
            }
            
            guard modelLoaded else {
                self.executeOnMainQueue {
                    self.updateState(.error("Failed to load 3D model file"))
                    completion(.error("Failed to load 3D model file"))
                }
                return
            }
            
            self.executeOnMainQueue {
                self.setupScene(scene)
                self.sceneView?.scene = scene
                
                // Disable ScrollableViewfinder gestures while 3D view is active
                self.container?.isUserInteractionEnabled = false
                
                self.updateState(.loaded)
                completion(.loaded)
            }
        }
    }
    
    // MARK: - Scene Setup
    private func setupScene(_ scene: SCNScene) {
        // Add ambient light
        let ambient = SCNLight()
        ambient.type = .ambient
        ambient.intensity = Configuration.ambientLightIntensity
        let ambientNode = SCNNode()
        ambientNode.light = ambient
        scene.rootNode.addChildNode(ambientNode)
        
        // Add directional key light
        let directional = SCNLight()
        directional.type = .directional
        directional.intensity = Configuration.directionalLightIntensity
        let directionalNode = SCNNode()
        directionalNode.light = directional
        directionalNode.position = SCNVector3(x: Configuration.cameraDistance, 
                                             y: Configuration.cameraDistance, 
                                             z: Configuration.cameraDistance)
        directionalNode.look(at: SCNVector3(x: 0, y: 0, z: 0))
        scene.rootNode.addChildNode(directionalNode)
        
        // Add fill light
        let fill = SCNLight()
        fill.type = .directional
        fill.intensity = Configuration.directionalLightIntensity * 0.5
        let fillNode = SCNNode()
        fillNode.light = fill
        fillNode.position = SCNVector3(x: -Configuration.cameraDistance, 
                                      y: Configuration.cameraDistance * 0.5, 
                                      z: Configuration.cameraDistance)
        fillNode.look(at: SCNVector3(x: 0, y: 0, z: 0))
        scene.rootNode.addChildNode(fillNode)
        
        // Set up camera if no camera exists in the scene
        if scene.rootNode.childNodes.first(where: { $0.camera != nil }) == nil {
            let camera = SCNCamera()
            camera.fieldOfView = 60
            camera.zNear = 0.1
            camera.zFar = 1000
            
            let cameraNode = SCNNode()
            cameraNode.camera = camera
            cameraNode.position = SCNVector3(x: 0, y: 0, z: Configuration.cameraDistance)
            scene.rootNode.addChildNode(cameraNode)
        }
    }
}
