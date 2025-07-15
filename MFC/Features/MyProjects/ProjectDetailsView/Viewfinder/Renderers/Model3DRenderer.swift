import UIKit
import SceneKit
import ModelIO
import SceneKit.ModelIO

/// Renders 3D model files into the `ViewfinderView`.
final class Model3DRenderer: ViewfinderRenderer {
    private var sceneView: SCNView?
    private weak var containerView: ScrollableViewfinder?

    func render(in view: ScrollableViewfinder, with file: ProjectFile) {
        guard file.type == .model3D else { return }

        let scnView = SCNView(frame: view.bounds)
        scnView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        scnView.backgroundColor = UIColor.systemBackground
        scnView.allowsCameraControl = true // Keep SceneKit's native controls
        scnView.defaultCameraController.maximumVerticalAngle = 180
        scnView.defaultCameraController.minimumVerticalAngle = -180
        scnView.defaultCameraController.inertiaEnabled = true

        let scene = SCNScene()
        scnView.scene = scene

        // Attempt to load using ModelIO first for wide format support.
        let asset = MDLAsset(url: file.url)
        let objScene = SCNScene(mdlAsset: asset)
        if !objScene.rootNode.childNodes.isEmpty {
            for child in objScene.rootNode.childNodes {
                scene.rootNode.addChildNode(child)
            }
        } else if let fallbackScene = try? SCNScene(url: file.url, options: nil) {
            for child in fallbackScene.rootNode.childNodes {
                scene.rootNode.addChildNode(child)
            }
        }

        // Basic ambient light
        let ambient = SCNLight()
        ambient.type = .ambient
        ambient.intensity = 1000
        let lightNode = SCNNode()
        lightNode.light = ambient
        scene.rootNode.addChildNode(lightNode)

        // Add directional key light
        let directional = SCNLight()
        directional.type = .directional
        directional.intensity = 800
        let directionalNode = SCNNode()
        directionalNode.light = directional
        directionalNode.position = SCNVector3(x: 5, y: 5, z: 5)
        directionalNode.look(at: SCNVector3(x: 0, y: 0, z: 0))
        scene.rootNode.addChildNode(directionalNode)

        // Disable ScrollableViewfinder gestures while 3D view is active
        view.isUserInteractionEnabled = false
        containerView = view

        view.displayContent(scnView)
        self.sceneView = scnView
    }

    func cleanUp() {
        containerView?.isUserInteractionEnabled = true
        sceneView?.scene = nil
        sceneView?.removeFromSuperview()
        sceneView = nil
        containerView = nil
    }
}
