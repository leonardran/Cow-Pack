//
//  PetScene.swift
//  Cow Pack 🐄
//

import AppKit
import SceneKit

/// The desktop-sized stage: a transparent scene holding the cow, an invisible ground plane used
/// for hit testing, and a fixed three-quarter camera.
///
/// The scene is laid out so that 100 points on screen are one scene unit, which keeps the
/// cow the same size everywhere on the desktop.
final class PetScene {

    static let groundName = "petGround"
    static let pointsPerUnit: CGFloat = 100

    let scene = SCNScene()
    private(set) var cow = CowModel()
    let ground = SCNNode()
    /// Her shadow on the desktop, shown only when the setting asks for it.
    let shadowNode = SCNNode()
    /// The bales of hay dropped for her.
    let hay: HayField
    let cameraNode = SCNNode()
    let camera = SCNCamera()

    init() {
        hay = HayField(in: scene)
        buildEnvironment()
        buildCamera()
        buildLights()
        buildGround()
        buildShadow()
        scene.rootNode.addChildNode(cow.root)
    }

    /// Swaps the cow on the desktop for another look, keeping everything else in place.
    func replaceCow(with model: CowModel) {
        cow.root.removeFromParentNode()
        cow = model
        scene.rootNode.addChildNode(model.root)
    }

    /// Fits the projection to the window so one scene unit is always `pointsPerUnit` points.
    func updateProjection(viewportSize: CGSize) {
        guard viewportSize.height > 1 else { return }
        camera.orthographicScale = viewportSize.height / (Self.pointsPerUnit * 2)
    }

    // MARK: - Building

    private func buildEnvironment() {
        guard let image = CowTextures.environment() else { return }
        scene.lightingEnvironment.contents = image
        scene.lightingEnvironment.intensity = 1.0
    }

    private func buildCamera() {
        camera.usesOrthographicProjection = true
        camera.zNear = 0.1
        camera.zFar = 600
        cameraNode.name = "petCamera"
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 6.4, 15.0)
        cameraNode.look(at: SCNVector3(0, 0.65, 0), up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 0, -1))
        scene.rootNode.addChildNode(cameraNode)
    }

    private func buildLights() {
        let ambient = SCNLight()
        ambient.type = .ambient
        ambient.color = NSColor(srgbRed: 0.74, green: 0.79, blue: 0.88, alpha: 1)
        ambient.intensity = 260
        let ambientNode = SCNNode()
        ambientNode.light = ambient
        scene.rootNode.addChildNode(ambientNode)

        let key = SCNLight()
        key.type = .directional
        key.color = NSColor(srgbRed: 1.0, green: 0.97, blue: 0.92, alpha: 1)
        key.intensity = 620
        let keyNode = SCNNode()
        keyNode.light = key
        keyNode.position = SCNVector3(-4.5, 7.0, 6.0)
        keyNode.look(at: SCNVector3(0, 0.8, 0), up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 0, -1))
        scene.rootNode.addChildNode(keyNode)

        let fill = SCNLight()
        fill.type = .directional
        fill.color = NSColor(srgbRed: 0.82, green: 0.88, blue: 1.0, alpha: 1)
        fill.intensity = 240
        let fillNode = SCNNode()
        fillNode.light = fill
        fillNode.position = SCNVector3(6.0, 3.5, -2.0)
        fillNode.look(at: SCNVector3(0, 0.8, 0), up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 0, -1))
        scene.rootNode.addChildNode(fillNode)
    }

    private func buildGround() {
        let plane = SCNPlane(width: 200, height: 200)
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = NSColor.clear
        material.isDoubleSided = true
        material.writesToDepthBuffer = false
        material.readsFromDepthBuffer = false
        plane.firstMaterial = material

        ground.name = Self.groundName
        ground.geometry = plane
        ground.eulerAngles = SCNVector3(-CGFloat.pi / 2, 0, 0)
        scene.rootNode.addChildNode(ground)
    }

    private func buildShadow() {
        let plane = SCNPlane(width: 3.3, height: 2.7)
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = CowTextures.contactShadow()
        material.blendMode = .alpha
        material.writesToDepthBuffer = false
        material.isDoubleSided = false
        plane.firstMaterial = material

        shadowNode.name = "contactShadow"
        shadowNode.geometry = plane
        shadowNode.eulerAngles = SCNVector3(-CGFloat.pi / 2, 0, 0)
        shadowNode.position = SCNVector3(0, 0.02, 0)
        shadowNode.isHidden = true
        scene.rootNode.addChildNode(shadowNode)
    }
}
