import AppKit
import LuckyTwelveCore
import SceneKit

final class PinballStage3D {
    let scene = SCNScene()
    let rootNode = SCNNode()
    let cameraNode = SCNNode()
    let ballNode = SCNNode()
    let ballShadowNode = SCNNode()

    private let leverPullNode = SCNNode()
    private let leverSpringNode = SCNNode()

    private var laneHighlights: [SCNNode] = []
    private var laneBulbs: [SCNNode] = []
    private var laneBulbMaterials: [SCNMaterial] = []
    private var laneNumberMaterials: [SCNMaterial] = []
    private var pegNodes: [SCNNode] = []
    private var laneHalos: [SCNNode] = []

    private var litLanes: Set<Int> = []
    private var resultLane: Int?
    private var resultWin = false
    private var isChasing = false
    private var chaseHead = 0

    private let zShift: CGFloat = 12.0
    private let ballCenterHeight: CGFloat = 0.30

    private let redMain = nsColor(0xC20A0A)
    private let redHot = nsColor(0xDE1A15)
    private let redDim = nsColor(0x4A0A08)
    private let redOff = nsColor(0x210807)
    private let gateBaseColor = nsColor(0x10151B)
    private let creamColor = nsColor(0xF4E7C9)

    init() {
        configureScene()
        buildDeck()
        buildWalls()
        buildHardware()
        buildPegs()
        buildLanes()
        buildLaunchMechanism()
        buildReturnTrough()
        buildBall()
        prepareRound()
    }

    // MARK: - Coordinates and helpers

    private func world(_ x: Double, _ y: Double, _ height: CGFloat = 0) -> SCNVector3 {
        SCNVector3(x: CGFloat(x), y: height, z: zShift - CGFloat(y))
    }

    private func world(_ point: PinballPoint, _ height: CGFloat = 0) -> SCNVector3 {
        world(point.x, point.y, height)
    }

    private func material(
        diffuse: NSColor,
        emission: NSColor? = nil,
        specular: NSColor? = nil,
        shininess: CGFloat = 0.25,
        lighting: SCNMaterial.LightingModel = .blinn
    ) -> SCNMaterial {
        let m = SCNMaterial()
        m.diffuse.contents = diffuse
        m.lightingModel = lighting
        if let specular {
            m.specular.contents = specular
            m.shininess = shininess
        }
        if let emission { m.emission.contents = emission }
        return m
    }

    private func constantMaterial(_ color: NSColor) -> SCNMaterial {
        material(diffuse: color, lighting: .constant)
    }

    // MARK: - Scene, camera, lights

    private func configureScene() {
        scene.background.contents = nsColor(0x03120F)
        scene.rootNode.addChildNode(rootNode)
        scene.lightingEnvironment.contents = Self.lightingEnvironmentImage()
        scene.lightingEnvironment.intensity = 0.9

        let camera = SCNCamera()
        camera.fieldOfView = 48
        camera.zNear = 0.1
        camera.zFar = 120
        camera.wantsHDR = true
        camera.wantsExposureAdaptation = false
        camera.bloomIntensity = 0.20
        camera.bloomThreshold = 1.55
        camera.bloomBlurRadius = 8
        camera.exposureOffset = 0.45
        camera.colorFringeIntensity = 0.0
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 12.5, 17.5)
        cameraNode.look(at: SCNVector3(0, 0, 7.5))
        cameraNode.name = "pinball-camera"
        scene.rootNode.addChildNode(cameraNode)

        let ambient = SCNLight()
        ambient.type = .ambient
        ambient.color = nsColor(0x9DBAAE)
        ambient.intensity = 180
        let ambientNode = SCNNode(); ambientNode.light = ambient
        rootNode.addChildNode(ambientNode)

        let key = SCNLight()
        key.type = .directional
        key.color = nsColor(0xFFF1D6)
        key.intensity = 520
        let keyNode = SCNNode(); keyNode.light = key
        keyNode.position = SCNVector3(-3.5, 15, 8)
        keyNode.look(at: SCNVector3(0, 0, 0.2))
        rootNode.addChildNode(keyNode)

        let fill = SCNLight()
        fill.type = .omni
        fill.color = nsColor(0x83E2C5)
        fill.intensity = 270
        fill.attenuationStartDistance = 6
        fill.attenuationEndDistance = 30
        fill.attenuationFalloffExponent = 1.7
        let fillNode = SCNNode(); fillNode.light = fill
        fillNode.position = SCNVector3(1.5, 8.5, 4.5)
        rootNode.addChildNode(fillNode)

        let warm = SCNLight()
        warm.type = .omni
        warm.color = nsColor(0xFFC659)
        warm.intensity = 190
        warm.attenuationStartDistance = 4
        warm.attenuationEndDistance = 20
        warm.attenuationFalloffExponent = 2.0
        let warmNode = SCNNode(); warmNode.light = warm
        warmNode.position = SCNVector3(-2.8, 4.5, -5.0)
        rootNode.addChildNode(warmNode)
    }

    // MARK: - Cabinet and board surface

    private func buildDeck() {
        let wood = material(diffuse: nsColor(0x2A1914), specular: nsColor(0x75543C), shininess: 0.32)
        let under = SCNBox(width: 14.8, height: 0.7, length: 12.6, chamferRadius: 0.55)
        under.materials = [wood]
        let underNode = SCNNode(geometry: under)
        underNode.position = SCNVector3(0.28, -0.43, 6.25)
        rootNode.addChildNode(underNode)

        let felt = material(diffuse: nsColor(0x0B241E), specular: nsColor(0x21483C), shininess: 0.12)
        let surface = SCNBox(width: 14.0, height: 0.3, length: 12.0, chamferRadius: 0.2)
        surface.materials = [felt]
        let surfaceNode = SCNNode(geometry: surface)
        surfaceNode.position = SCNVector3(0.3, -0.15, 6.2)
        rootNode.addChildNode(surfaceNode)

        // Painted pinboard face from the reference 弹珠机大师.
        let art = SCNPlane(width: CGFloat(PinballTable3D.right - PinballTable3D.left), height: CGFloat(PinballTable3D.topY))
        let artMat = material(diffuse: .white, lighting: .constant)
        artMat.diffuse.contents = BoardArtwork3D.image
        art.materials = [artMat]
        let artNode = SCNNode(geometry: art)
        artNode.eulerAngles.x = -CGFloat.pi / 2
        artNode.position = world(PinballTable3D.centerX, PinballTable3D.topY / 2, 0.018)
        artNode.castsShadow = false
        rootNode.addChildNode(artNode)

        // A soft diagonal glass sheen makes the flat pinboard read as a
        // covered, polished arcade surface.
        let sheen = SCNPlane(width: CGFloat(PinballTable3D.right - PinballTable3D.left), height: CGFloat(PinballTable3D.topY))
        let sheenMat = SCNMaterial()
        sheenMat.lightingModel = .constant
        sheenMat.diffuse.contents = Self.glassSheenImage()
        sheenMat.blendMode = .add
        sheenMat.writesToDepthBuffer = false
        sheenMat.readsFromDepthBuffer = false
        sheen.materials = [sheenMat]
        let sheenNode = SCNNode(geometry: sheen)
        sheenNode.eulerAngles.x = -CGFloat.pi / 2
        sheenNode.position = world(PinballTable3D.centerX, PinballTable3D.topY / 2, 0.62)
        sheenNode.renderingOrder = 12
        sheenNode.castsShadow = false
        rootNode.addChildNode(sheenNode)
    }

    private func addCapsule(
        from a: PinballPoint,
        to b: PinballPoint,
        radius: CGFloat,
        height: Float,
        material: SCNMaterial
    ) -> SCNNode {
        let wa = world(a, CGFloat(height))
        let wb = world(b, CGFloat(height))
        let dx = wb.x - wa.x
        let dz = wb.z - wa.z
        let length = sqrt(dx * dx + dz * dz)
        let geometry = SCNCapsule(capRadius: radius, height: length + radius * 2)
        geometry.materials = [material]
        let node = SCNNode(geometry: geometry)
        node.position = SCNVector3((wa.x + wb.x) * 0.5, CGFloat(height), (wa.z + wb.z) * 0.5)
        let q = simd_quatf(
            from: SIMD3<Float>(0, 1, 0),
            to: simd_normalize(SIMD3<Float>(Float(dx), 0, Float(dz)) + SIMD3<Float>(0.00001, 0, 0.00001))
        )
        node.simdOrientation = q
        node.castsShadow = false
        rootNode.addChildNode(node)
        return node
    }

    private func buildWalls() {
        let gasketMaterial = material(
            diffuse: nsColor(0x66583C),
            emission: nsColor(0x171208),
            specular: creamColor,
            shininess: 0.35
        )
        let railMaterial = material(
            diffuse: nsColor(0xCFDAD1),
            emission: nsColor(0x263D34),
            specular: .white,
            shininess: 0.75
        )
        for wall in PinballTable3D.walls {
            _ = addCapsule(from: wall.a, to: wall.b, radius: CGFloat(wall.radius) + 0.055, height: 0.075, material: gasketMaterial)
            _ = addCapsule(from: wall.a, to: wall.b, radius: CGFloat(wall.radius), height: 0.17, material: railMaterial)
        }
    }

    /// Small chrome bolt caps on the rail corners; decorative only (the Box2D
    /// wall radius is unchanged).
    private func buildHardware() {
        let capMat = material(diffuse: nsColor(0xE6EEE9), emission: nsColor(0x1B2A25), specular: .white, shininess: 1.0)
        let slotMat = constantMaterial(nsColor(0x303C37))
        let spots: [(Double, Double)] = [
            (-5.41, 10.04), (5.41, 10.04),
            (-5.68, 2.0), (5.78, 2.0),
            (-5.68, 5.4), (5.78, 5.4)
        ]
        for (index, spot) in spots.enumerated() {
            let bolt = SCNCylinder(radius: 0.078, height: 0.036)
            bolt.materials = [capMat]
            let boltNode = SCNNode(geometry: bolt)
            boltNode.position = world(spot.0, spot.1, 0.252)
            rootNode.addChildNode(boltNode)
            let slot = SCNBox(width: 0.092, height: 0.006, length: 0.016, chamferRadius: 0.006)
            slot.materials = [slotMat]
            let slotNode = SCNNode(geometry: slot)
            slotNode.position = world(spot.0, spot.1, 0.273)
            slotNode.eulerAngles.y = CGFloat(index) * 0.61
            rootNode.addChildNode(slotNode)
        }
    }

    // MARK: - The reference's staggered silver pin field

    private func buildPegs() {
        let body = material(
            diffuse: nsColor(0xCDD8DF),
            emission: nsColor(0x191F25),
            specular: .white,
            shininess: 0.8
        )
        let cap = material(diffuse: nsColor(0xDCE5E8), specular: .white, shininess: 0.8)
        let flangeMat = material(diffuse: nsColor(0x8C9CA2), emission: nsColor(0x121A1D), specular: .white, shininess: 0.9)
        pegNodes.reserveCapacity(PinballTable3D.pegs.count)
        for peg in PinballTable3D.pegs {
            let group = SCNNode()
            group.position = world(peg.x, peg.y, 0.25)
            let h: CGFloat = peg.isLarge ? 0.38 : 0.30
            let flange = SCNCylinder(radius: CGFloat(peg.radius) * (peg.isLarge ? 1.42 : 1.32), height: 0.026)
            flange.materials = [flangeMat]
            let flangeNode = SCNNode(geometry: flange)
            flangeNode.position.y = -0.225
            group.addChildNode(flangeNode)
            let flangeRim = SCNTorus(ringRadius: CGFloat(peg.radius) * 1.24, pipeRadius: 0.016)
            flangeRim.materials = [cap]
            let flangeRimNode = SCNNode(geometry: flangeRim)
            flangeRimNode.position.y = -0.213
            group.addChildNode(flangeRimNode)
            let stem = SCNCapsule(capRadius: CGFloat(peg.radius), height: h)
            stem.materials = [body]
            let stemNode = SCNNode(geometry: stem)
            stemNode.position.y = 0.02
            group.addChildNode(stemNode)
            let top = SCNSphere(radius: CGFloat(peg.radius) * 0.72)
            top.materials = [cap]
            let topNode = SCNNode(geometry: top)
            topNode.position.y = h * 0.35
            group.addChildNode(topNode)
            rootNode.addChildNode(group)
            pegNodes.append(group)
        }
    }

    // MARK: - Twelve red channel lamps above twelve black gate slots

    private func buildLanes() {
        let laneW = CGFloat(PinballTable3D.laneWidth)
        let gateCenterY = 1.085
        let gateLength: CGFloat = 0.96
        let lampY = 2.30
        let haloImage = Self.radialHaloImage()

        for index in 0..<PinballTable3D.laneCount {
            let centerX = PinballTable3D.laneCenter(index)

            // Black vertical gate slot (lights red on a winning lane).
            let gate = SCNBox(width: laneW * 0.50, height: 0.014, length: gateLength, chamferRadius: 0.20)
            let gateMat = constantMaterial(gateBaseColor)
            gate.materials = [gateMat]
            let gateNode = SCNNode(geometry: gate)
            gateNode.position = world(centerX, gateCenterY, 0.05)
            rootNode.addChildNode(gateNode)
            laneHighlights.append(gateNode)

            // Two thin cream guides alongside the gate.
            let guideMat = material(diffuse: creamColor.withAlphaComponent(0.72), specular: creamColor, shininess: 0.2)
            for dx in [-CGFloat(laneW) * 0.31, CGFloat(laneW) * 0.31] {
                let rail = SCNBox(width: 0.035, height: 0.018, length: gateLength + 0.12, chamferRadius: 0.01)
                rail.materials = [guideMat]
                let railNode = SCNNode(geometry: rail)
                railNode.position = world(Double(CGFloat(centerX) + dx), gateCenterY, 0.065)
                rootNode.addChildNode(railNode)
            }

            // Domed lamp lens + steel rim + additive halo when lit.
            let lamp = SCNSphere(radius: 0.22)
            lamp.segmentCount = 28
            let lampMat = constantMaterial(redOff)
            lamp.materials = [lampMat]
            let lampNode = SCNNode(geometry: lamp)
            lampNode.position = world(centerX, lampY, 0.062)
            lampNode.scale = SCNVector3(1, 0.30, 1)
            rootNode.addChildNode(lampNode)
            laneBulbs.append(lampNode)
            laneBulbMaterials.append(lampMat)

            let rim = SCNTorus(ringRadius: 0.235, pipeRadius: 0.027)
            rim.materials = [material(diffuse: nsColor(0xDFE8E3), emission: nsColor(0x1A2824), specular: .white, shininess: 0.8)]
            let rimNode = SCNNode(geometry: rim)
            rimNode.position = world(centerX, lampY, 0.075)
            rootNode.addChildNode(rimNode)

            let haloPlane = SCNPlane(width: 0.70, height: 0.70)
            let haloMat = SCNMaterial()
            haloMat.lightingModel = .constant
            haloMat.diffuse.contents = haloImage
            haloMat.blendMode = .add
            haloMat.writesToDepthBuffer = false
            haloMat.readsFromDepthBuffer = false
            haloPlane.materials = [haloMat]
            let haloNode = SCNNode(geometry: haloPlane)
            haloNode.eulerAngles.x = -CGFloat.pi / 2
            haloNode.position = world(centerX, lampY, 0.102)
            haloNode.isHidden = true
            haloNode.renderingOrder = 3
            haloNode.castsShadow = false
            rootNode.addChildNode(haloNode)
            laneHalos.append(haloNode)

            // Lane number below the gate.
            let numberGeo = SCNText(string: String(format: "%02d", index + 1), extrusionDepth: 0.006)
            numberGeo.font = NSFont(name: "AvenirNextCondensed-Bold", size: 0.29) ?? NSFont.boldSystemFont(ofSize: 0.29)
            numberGeo.flatness = 0.2
            let numberMat = constantMaterial(creamColor.withAlphaComponent(0.55))
            numberGeo.materials = [numberMat]
            let numberNode = SCNNode(geometry: numberGeo)
            let bb = numberNode.boundingBox
            numberNode.pivot = SCNMatrix4MakeTranslation((bb.min.x + bb.max.x) * 0.5, (bb.min.y + bb.max.y) * 0.5, 0)
            numberNode.position = world(centerX, 1.80, 0.075)
            numberNode.eulerAngles.x = -CGFloat.pi / 2
            rootNode.addChildNode(numberNode)
            laneNumberMaterials.append(numberMat)
        }
    }

    // MARK: - Right-side spring shooter guide and lever

    private func buildLaunchMechanism() {
        let railMat = material(
            diffuse: nsColor(0xAAB9AE),
            emission: nsColor(0x2B3F36),
            specular: creamColor,
            shininess: 0.85
        )
        let halfWidth = 0.31
        var prevA: PinballPoint?
        var prevB: PinballPoint?
        var distance = 0.0
        while distance <= PinballTable3D.guideLength {
            let p = PinballTable3D.guidePoint(at: distance)
            let tangent = PinballTable3D.guideTangent(at: distance)
            let normal = tangent.perpendicular
            let a = p + normal * halfWidth
            let b = p - normal * halfWidth
            if let prevA, let prevB {
                _ = addCapsule(from: prevA, to: a, radius: 0.034, height: 0.215, material: railMat)
                _ = addCapsule(from: prevB, to: b, radius: 0.034, height: 0.215, material: railMat)
            }
            prevA = a; prevB = b
            distance += 0.40
        }

        // Top drop gate (small red ring).
        let gate = SCNTorus(ringRadius: 0.265, pipeRadius: 0.042)
        gate.materials = [material(diffuse: redMain, emission: redMain.withAlphaComponent(0.45), specular: creamColor, shininess: 0.7)]
        let gateNode = SCNNode(geometry: gate)
        gateNode.position = world(PinballTable3D.centerX, PinballTable3D.guideExitY, 0.19)
        gateNode.eulerAngles.x = -CGFloat.pi / 2
        rootNode.addChildNode(gateNode)

        // Right-front spring lever assembly (moved to the new cabinet's corner).
        let chromeMat = material(diffuse: nsColor(0xB8C4BD), specular: .white, shininess: 0.9)
        let knobMat = material(diffuse: nsColor(0xEA2D20), emission: nsColor(0x5B120C), specular: .white, shininess: 0.95)

        let knob = SCNSphere(radius: 0.18)
        knob.materials = [knobMat]
        let knobNode = SCNNode(geometry: knob)
        knobNode.position = world(6.82, 1.42, 0.36)
        leverPullNode.addChildNode(knobNode)

        let shaft = SCNCylinder(radius: 0.055, height: 1.08)
        shaft.materials = [chromeMat]
        let shaftNode = SCNNode(geometry: shaft)
        shaftNode.eulerAngles.x = CGFloat.pi / 2
        shaftNode.position = world(6.82, 0.92, 0.25)
        leverPullNode.addChildNode(shaftNode)

        let collar = SCNTorus(ringRadius: 0.135, pipeRadius: 0.035)
        collar.materials = [material(diffuse: creamColor, specular: creamColor, shininess: 0.7)]
        let collarNode = SCNNode(geometry: collar)
        collarNode.position = world(6.82, 1.27, 0.25)
        collarNode.eulerAngles.x = CGFloat.pi / 2
        leverPullNode.addChildNode(collarNode)

        rootNode.addChildNode(leverPullNode)

        for index in 0..<5 {
            let ring = SCNTorus(ringRadius: 0.12, pipeRadius: 0.022)
            ring.materials = [material(diffuse: nsColor(0xC6CEC8), specular: .white, shininess: 0.8)]
            let ringNode = SCNNode(geometry: ring)
            ringNode.position = world(6.82, 0.44 + Double(index) * 0.10, 0.17)
            ringNode.eulerAngles.x = CGFloat.pi / 2
            leverSpringNode.addChildNode(ringNode)
        }
        rootNode.addChildNode(leverSpringNode)

        let housing = SCNBox(width: 0.56, height: 0.30, length: 0.86, chamferRadius: 0.13)
        housing.materials = [material(diffuse: nsColor(0xE6D9BF), specular: creamColor, shininess: 0.45)]
        let housingNode = SCNNode(geometry: housing)
        housingNode.position = world(6.82, 0.43, 0.05)
        rootNode.addChildNode(housingNode)

        let labelGeo = SCNText(string: "拉杆", extrusionDepth: 0.005)
        labelGeo.font = NSFont(name: "PingFangSC-Semibold", size: 0.25) ?? NSFont.boldSystemFont(ofSize: 0.25)
        labelGeo.materials = [constantMaterial(creamColor.withAlphaComponent(0.7))]
        let labelNode = SCNNode(geometry: labelGeo)
        let bb = labelNode.boundingBox
        labelNode.pivot = SCNMatrix4MakeTranslation((bb.min.x + bb.max.x) * 0.5, (bb.min.y + bb.max.y) * 0.5, 0)
        labelNode.position = world(6.82, 1.84, 0.07)
        labelNode.eulerAngles.x = -CGFloat.pi / 2
        rootNode.addChildNode(labelNode)
    }

    // MARK: - Return trough

    private func buildReturnTrough() {
        let baseMat = constantMaterial(nsColor(0x102821))
        let railMat = material(diffuse: nsColor(0x8A9C91), emission: nsColor(0x2D453A), specular: creamColor, shininess: 0.6)

        let trough = SCNBox(width: 11.0, height: 0.02, length: 0.30, chamferRadius: 0.05)
        trough.materials = [baseMat]
        let troughNode = SCNNode(geometry: trough)
        troughNode.position = world(0.15, 0.30, 0.022)
        rootNode.addChildNode(troughNode)

        for y in [0.16, 0.44] {
            let rim = SCNBox(width: 11.0, height: 0.05, length: 0.035, chamferRadius: 0.02)
            rim.materials = [railMat]
            let rimNode = SCNNode(geometry: rim)
            rimNode.position = world(0.15, y, 0.10)
            rootNode.addChildNode(rimNode)
        }

        _ = addCapsule(from: PinballPoint(x: 5.55, y: 0.30), to: PinballPoint(x: 6.27, y: 0.52), radius: 0.035, height: 0.19, material: railMat)

    }

    private func buildBall() {
        let sphere = SCNSphere(radius: 0.285)
        sphere.segmentCount = 40
        let steelMat = SCNMaterial()
        steelMat.lightingModel = .physicallyBased
        steelMat.diffuse.contents = nsColor(0xAEBDB8)
        steelMat.metalness.contents = 0.88
        steelMat.roughness.contents = 0.19
        sphere.materials = [steelMat]
        ballNode.geometry = sphere
        ballNode.name = "steel-ball"
        ballNode.castsShadow = false

        let glint = SCNSphere(radius: 0.055)
        glint.materials = [constantMaterial(NSColor.white.withAlphaComponent(0.85))]
        let glintNode = SCNNode(geometry: glint)
        glintNode.position = SCNVector3(-0.11, 0.12, 0.16)
        ballNode.addChildNode(glintNode)

        let glint2 = SCNSphere(radius: 0.026)
        glint2.materials = [constantMaterial(NSColor.white.withAlphaComponent(0.58))]
        let glintNode2 = SCNNode(geometry: glint2)
        glintNode2.position = SCNVector3(0.13, 0.02, 0.18)
        ballNode.addChildNode(glintNode2)

        let halo = SCNLight()
        halo.type = .omni
        halo.color = nsColor(0xE9FFF5)
        halo.intensity = 90
        halo.attenuationStartDistance = 0.4
        halo.attenuationEndDistance = 4
        let haloNode = SCNNode(); haloNode.light = halo
        haloNode.position = SCNVector3(0, 0.5, 0.2)
        ballNode.addChildNode(haloNode)
        rootNode.addChildNode(ballNode)

        let shadowPlane = SCNPlane(width: 0.78, height: 0.78)
        shadowPlane.firstMaterial?.diffuse.contents = Self.radialShadowImage()
        shadowPlane.firstMaterial?.lightingModel = .constant
        shadowPlane.firstMaterial?.writesToDepthBuffer = false
        shadowPlane.firstMaterial?.readsFromDepthBuffer = true
        ballShadowNode.geometry = shadowPlane
        ballShadowNode.eulerAngles.x = -CGFloat.pi / 2
        ballShadowNode.renderingOrder = -1
        rootNode.addChildNode(ballShadowNode)
    }

    private static func radialShadowImage() -> CGImage? {
        let size = 128
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let center = CGPoint(x: size / 2, y: size / 2)
        let colors = [CGColor(red: 0, green: 0, blue: 0, alpha: 0.55), CGColor(red: 0, green: 0, blue: 0, alpha: 0)] as CFArray
        guard let gradient = CGGradient(colorsSpace: space, colors: colors, locations: [0, 1]) else { return nil }
        context.drawRadialGradient(gradient, startCenter: center, startRadius: 4, endCenter: center, endRadius: 62, options: [])
        return context.makeImage()
    }

    /// Tiny studio-style reflection map for the PBR steel ball.
    private static func lightingEnvironmentImage() -> NSImage {
        let size = NSSize(width: 512, height: 256)
        return NSImage(size: size, flipped: false) { rect in
            NSGradient(colors: [
                NSColor(calibratedRed: 0.05, green: 0.11, blue: 0.12, alpha: 1),
                NSColor(calibratedRed: 0.70, green: 0.88, blue: 0.80, alpha: 1),
                NSColor(calibratedRed: 0.98, green: 0.91, blue: 0.68, alpha: 1)
            ])?.draw(in: rect, angle: 90)
            NSColor(calibratedWhite: 1, alpha: 0.9).setFill()
            NSBezierPath(ovalIn: CGRect(x: 150, y: 150, width: 170, height: 56)).fill()
            return true
        }
    }

    /// Transparent diagonal highlight laid over the playfield like a glass pane.
    private static func glassSheenImage() -> NSImage {
        let size = NSSize(width: 512, height: 512)
        return NSImage(size: size, flipped: true) { rect in
            guard let context = NSGraphicsContext.current?.cgContext,
                  let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) else { return false }
            context.saveGState()
            let band = CGMutablePath()
            band.move(to: CGPoint(x: 0, y: 0))
            band.addLine(to: CGPoint(x: 175, y: 0))
            band.addLine(to: CGPoint(x: 0, y: 112))
            band.closeSubpath()
            context.addPath(band)
            context.clip()
            let colors = [
                NSColor(calibratedWhite: 1, alpha: 0.085).cgColor,
                NSColor(calibratedWhite: 1, alpha: 0.0).cgColor
            ] as CFArray
            if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0, 1]) {
                context.drawLinearGradient(gradient,
                                           start: CGPoint(x: 0, y: 0),
                                           end: CGPoint(x: 175, y: 112),
                                           options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            }
            context.restoreGState()
            return true
        }
    }

    private static func radialHaloImage() -> CGImage? {
        let size = 128
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let center = CGPoint(x: size / 2, y: size / 2)
        let colors = [
            CGColor(red: 1.0, green: 0.78, blue: 0.45, alpha: 0.78),
            CGColor(red: 1.0, green: 0.18, blue: 0.07, alpha: 0.28),
            CGColor(red: 1.0, green: 0.08, blue: 0.04, alpha: 0)
        ] as CFArray
        guard let gradient = CGGradient(colorsSpace: space, colors: colors, locations: [0, 0.36, 1]) else { return nil }
        context.drawRadialGradient(gradient, startCenter: center, startRadius: 2, endCenter: center, endRadius: 62, options: [])
        return context.makeImage()
    }

    // MARK: - State changes

    func prepareRound() {
        ballNode.removeAllActions()
        ballShadowNode.removeAllActions()
        litLanes = []
        resultLane = nil
        resultWin = false
        isChasing = false
        chaseHead = 0
        updateLaneVisuals()
        placeBallAtLauncher()
        setCharge(nil)
    }

    func placeBallAtLauncher() {
        setBall(PinballTable3D.guide[0])
    }

    func setBall(_ point: PinballPoint) {
        ballNode.position = world(point, ballCenterHeight)
        ballShadowNode.position = world(point.x + 0.10, point.y + 0.12, 0.058)
    }

    func setLitLanes(_ lanes: Set<Int>) {
        isChasing = false
        litLanes = lanes
        resultLane = nil
        resultWin = false
        updateLaneVisuals()
    }

    func beginChase() {
        isChasing = true
        chaseHead = 0
        updateLaneVisuals()
    }

    func setChaseHead(_ head: Int) {
        guard isChasing else { return }
        let normalized = ((head % PinballTable3D.laneCount) + PinballTable3D.laneCount) % PinballTable3D.laneCount
        if normalized == chaseHead { return }
        chaseHead = normalized
        updateLaneVisuals()
    }

    func showOutcome(lane: Int, isWin: Bool) {
        isChasing = false
        resultLane = lane
        resultWin = isWin
        updateLaneVisuals()
    }

    private func updateLaneVisuals() {
        let modifier = PinballTable3D.laneCount
        for index in 0..<PinballTable3D.laneCount {
            let isLit = litLanes.contains(index)
            let isResult = resultLane == index
            let chaseLit = isChasing && (index == chaseHead || index == (chaseHead + 4) % modifier || index == (chaseHead + 8) % modifier)
            let gateColor: NSColor

            if isResult {
                gateColor = resultWin ? redHot : redDim
                laneBulbMaterials[index].diffuse.contents = resultWin ? redHot : redDim
                laneNumberMaterials[index].diffuse.contents = resultWin ? redHot : redDim
            } else if isLit {
                gateColor = redMain
                laneBulbMaterials[index].diffuse.contents = redMain
                laneNumberMaterials[index].diffuse.contents = redMain
            } else {
                gateColor = gateBaseColor
                laneBulbMaterials[index].diffuse.contents = chaseLit ? redMain : redOff
                laneNumberMaterials[index].diffuse.contents = creamColor.withAlphaComponent(0.55)
            }
            laneHighlights[index].geometry?.firstMaterial?.diffuse.contents = gateColor

            // Additive light halo: only actual lit / chase lanes glow.
            let glowing = isLit || chaseLit || (isResult && resultWin)
            laneHalos[index].isHidden = !glowing
            let haloScale: CGFloat = (isResult && resultWin) ? 1.24 : (glowing ? 1.0 : 0.9)
            laneHalos[index].scale = SCNVector3(haloScale, 1, haloScale)
        }
    }

    func showSimulation(_ simulation: PinballSimulation, events: [PinballHitEvent]) {
        setBall(simulation.ball)

        var flashes = 0
        for event in events {
            if flashes >= 12 { break }
            guard event.pegIndex >= 0, event.pegIndex < pegNodes.count else { continue }
            let node = pegNodes[event.pegIndex]
            node.removeAction(forKey: "hit")
            node.runAction(SCNAction.sequence([
                SCNAction.scale(to: 1.32, duration: 0.03),
                SCNAction.scale(to: 1.0, duration: 0.16)
            ]), forKey: "hit")
            flashes += 1
        }
    }

    func setCharge(_ power: Double?) {
        guard let p = power else {
            leverPullNode.position = SCNVector3(0, 0, 0)
            leverSpringNode.scale = SCNVector3(1, 1, 1)
            return
        }
        let clamped = CGFloat(min(1, max(0, p)))
        leverPullNode.position = SCNVector3(0, 0, clamped * 0.52)
        leverSpringNode.scale = SCNVector3(1, 1, 1)
    }

    // MARK: - Ball return

    func returnBall(lane: Int) {
        ballNode.removeAllActions()
        ballShadowNode.removeAllActions()

        let laneX = PinballTable3D.laneCenter(lane)
        let lx = CGFloat(laneX)
        let startY = max(0.95, min(1.50, Double(zShift - ballNode.position.z)))
        let start = SCNVector3(lx, ballCenterHeight, zShift - CGFloat(startY))
        let drop = SCNVector3(lx, ballCenterHeight, zShift - 0.30)
        let across = SCNVector3(5.55, ballCenterHeight, zShift - 0.30)
        let finish = world(PinballTable3D.guide[0], ballCenterHeight)

        ballNode.position = start
        ballShadowNode.position = world(laneX + 0.10, startY + 0.12, 0.058)

        let duration: Double = 1.5
        let action = SCNAction.customAction(duration: duration) { [weak self] _, elapsed in
            guard let self else { return }
            let u = min(1.0, Double(elapsed) / duration)

            if u < 0.30 {
                let k = CGFloat(u / 0.30)
                let t = k * k
                self.ballNode.position = SCNVector3(start.x, start.y, start.z + (drop.z - start.z) * t)
                self.ballShadowNode.position = SCNVector3(start.x + 0.10, 0.058, start.z + (drop.z - start.z) * t + 0.12)
            } else if u < 0.80 {
                let k = CGFloat((u - 0.30) / 0.50)
                let eased = k * k * (3 - 2 * k)
                self.ballNode.position = SCNVector3(drop.x + (across.x - drop.x) * eased, drop.y, drop.z)
                self.ballShadowNode.position = SCNVector3(drop.x + (across.x - drop.x) * eased + 0.10, 0.058, drop.z + 0.12)
            } else {
                let k = CGFloat((u - 0.80) / 0.20)
                let eased = k * k * (3 - 2 * k)
                self.ballNode.position = SCNVector3(across.x + (finish.x - across.x) * eased, across.y, across.z + (finish.z - across.z) * eased)
                self.ballShadowNode.position = SCNVector3(across.x + (finish.x - across.x) * eased + 0.10, 0.058, across.z + (finish.z - across.z) * eased + 0.12)
            }
        }
        ballNode.runAction(action)
    }
}

private func nsColor(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(
        calibratedRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}
