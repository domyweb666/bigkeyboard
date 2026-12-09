import SceneKit
import UIKit

private typealias Parts = ThemeKeyboard3DParts

/// 3D 鍵盤預覽的場景：鏡頭、燈、底板、鍵帽、鍵面字。
/// 換主題只換材質的顏色、鍵面字的貼圖和鍵帽的形狀，節點不重建，畫面不會閃。
/// 會動的部分（擺動、轉動、鍵帽下沉彈回）在 ThemeKeyboard3DRig+Motion.swift
final class ThemeKeyboard3DRig: NSObject {
    /// 預設往後斜放的角度（弧度；原型的 tx）
    static let defaultTilt: Float = -0.85
    /// 手指點得到的東西（鍵帽、底板）。鍵面字那一片不算，點到字等於點到底下的鍵帽
    static let touchable = 1 << 1

    /// 鏡頭的水平視角（度）和左右各看得到多寬。原型在手機直向上換算出來約 15 度、7.4；
    /// 這裡多留一點，轉到任何角度鍵盤的角都不會被切掉
    private static let fieldOfView: CGFloat = 15
    private static let visibleHalfWidth: CGFloat = 7.6
    /// 點在鍵與鍵的縫上，離最近的鍵不超過這麼遠就算那顆（縫才 0.12）；再遠就是點在底板邊上，不算
    private static let reach: CGFloat = 0.3
    /// 鍵帽沒按時中心的高度：底部埋進底板 0.08，倒角的邊才不會露在外面
    static let keyRestZ = Float(Parts.keyDepth / 2 - 0.08)

    let scene = SCNScene()
    let cameraNode = SCNNode()
    /// 左右轉的那一層（外）、前後傾的那一層（內）。分兩層是要「先傾斜、再左右轉」，跟原型的轉法一樣
    let yawNode = SCNNode()
    let tiltNode = SCNNode()
    var keyNodes: [SCNNode] = []

    /// 主執行緒（手勢）和 SceneKit 的繪圖執行緒都會碰 motion，一律先鎖
    let lock = NSLock()
    var motion = Keyboard3DMotion()
    /// 沒有東西在動了（在主執行緒叫）：視圖收到就停止重畫
    var onStill: (() -> Void)?

    private let trayMaterial: SCNMaterial
    private let zoneMaterials: [Character: SCNMaterial]
    private var labelMaterials: [SCNMaterial] = []
    /// 鍵帽形狀：同樣寬度、同樣圓角的只做一個；caps 是照分區複製出來配上顏色的
    private var shapes: [String: SCNGeometry] = [:]
    private var caps: [String: SCNGeometry] = [:]
    private var shown: (theme: KeyboardTheme, dark: Bool)?

    override init() {
        // super.init 之前 self 還沒建好，靜態函式用全名叫
        trayMaterial = ThemeKeyboard3DRig.solidMaterial()
        var materials: [Character: SCNMaterial] = [:]
        for zone in Parts.zones {
            materials[zone] = ThemeKeyboard3DRig.solidMaterial()
        }
        zoneMaterials = materials
        super.init()
        buildStage()
        buildBoard()
    }

    /// 換主題或深淺色
    func show(theme: KeyboardTheme, dark: Bool) {
        if let shown, shown.theme == theme, shown.dark == dark {
            return
        }
        shown = (theme, dark)
        let colors = dark ? theme.dark : theme.light
        let radius = Parts.cornerRadius(of: theme)
        let ink = KeyboardTheme.color(colors.text)
        // 包成一筆：顏色、圓角、字一起換上去，不會有哪一格只換了一半
        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0
        // 底板是系統畫在鍵盤底下的那個底色（跟平面預覽一樣）
        trayMaterial.diffuse.contents = KeyboardTheme.color(dark ? 0x2C2C2E : 0xE2E3E7)
        for (zone, material) in zoneMaterials {
            material.diffuse.contents = KeyboardTheme.color(Parts.hex(zone, in: colors))
        }
        for (index, slot) in Parts.slots.enumerated() {
            keyNodes[index].geometry = cap(for: slot, radius: radius)
            labelMaterials[index].diffuse.contents = Parts.label(for: slot, theme: theme)
            labelMaterials[index].multiply.contents = ink
        }
        SCNTransaction.commit()
    }

    /// 場景裡的一個點（手指點到的地方）算哪一顆鍵
    func key(nearWorld point: SCNVector3) -> Int? {
        let spot = tiltNode.convertPosition(point, from: nil)
        var nearest: Int?
        var nearestDistance = Self.reach
        for (index, slot) in Parts.slots.enumerated() {
            let dx = max(abs(CGFloat(spot.x) - slot.center.x) - slot.width / 2, 0)
            let dy = max(abs(CGFloat(spot.y) - slot.center.y) - Parts.keyHeight / 2, 0)
            let distance = hypot(dx, dy)
            if distance < nearestDistance {
                nearest = index
                nearestDistance = distance
            }
        }
        return nearest
    }

    /// 鏡頭和兩盞燈。燈釘在場景裡不跟著鍵盤轉，鍵盤一擺，鍵帽側面的明暗會跟著變
    private func buildStage() {
        let camera = SCNCamera()
        // 視角照「寬」算：不管視圖多高，左右看得到的範圍都一樣
        camera.projectionDirection = .horizontal
        camera.fieldOfView = Self.fieldOfView
        camera.zNear = 20
        camera.zFar = 120
        cameraNode.camera = camera
        let distance = Self.visibleHalfWidth / tan(Self.fieldOfView / 2 * .pi / 180)
        cameraNode.position = SCNVector3(x: 0, y: 0, z: Float(distance))
        scene.rootNode.addChildNode(cameraNode)

        // 兩盞加起來，預設角度下鍵面剛好是主題的原色（0.62 + 0.4 × 0.94 ≈ 1）；側面照到的少，比較暗
        let ambient = SCNLight()
        ambient.type = .ambient
        ambient.intensity = 620
        let ambientNode = SCNNode()
        ambientNode.light = ambient
        scene.rootNode.addChildNode(ambientNode)

        let sun = SCNLight()
        sun.type = .directional
        sun.intensity = 400
        sun.castsShadow = true
        sun.shadowColor = UIColor(white: 0, alpha: 0.3)
        sun.shadowRadius = 4
        sun.shadowSampleCount = 8
        let sunNode = SCNNode()
        sunNode.light = sun
        // 從左上前方照下來（原型的位置）
        sunNode.position = SCNVector3(x: -6, y: 12, z: 14)
        sunNode.look(at: SCNVector3(x: 0, y: 0, z: 0))
        scene.rootNode.addChildNode(sunNode)
    }

    /// 底板和每一顆鍵（鍵帽＋浮在鍵面上一點點的字）。鍵帽的形狀、顏色、字等 show 再放
    private func buildBoard() {
        tiltNode.eulerAngles.x = Self.defaultTilt
        yawNode.addChildNode(tiltNode)
        scene.rootNode.addChildNode(yawNode)

        let tray = SCNNode(
            geometry: Parts.slab(size: Parts.traySize, radius: 0.6, depth: Parts.trayDepth, chamfer: 0.08)
        )
        tray.geometry?.materials = [trayMaterial]
        // 底板的上表面在 z = 0
        tray.position.z = Float(-Parts.trayDepth / 2)
        tray.categoryBitMask = Self.touchable
        tiltNode.addChildNode(tray)

        for slot in Parts.slots {
            let cap = SCNNode()
            cap.position = SCNVector3(x: Float(slot.center.x), y: Float(slot.center.y), z: Self.keyRestZ)
            cap.categoryBitMask = Self.touchable
            let material = Self.labelMaterial()
            let face = SCNNode(geometry: SCNPlane(width: slot.width, height: Parts.keyHeight))
            face.geometry?.materials = [material]
            face.position.z = Float(Parts.keyDepth / 2 + 0.01)
            face.castsShadow = false
            // 字是半透明的貼圖，排在鍵帽之後畫
            face.renderingOrder = 1
            cap.addChildNode(face)
            tiltNode.addChildNode(cap)
            keyNodes.append(cap)
            labelMaterials.append(material)
        }
    }

    /// 這顆鍵的鍵帽：同樣寬度的鍵共用同一份形狀，只有材質（顏色）照分區各自的
    private func cap(for slot: Keyboard3DSlot, radius: CGFloat) -> SCNGeometry {
        let shapeKey = "\(Int((slot.width * 1000).rounded()))-\(Int((radius * 1000).rounded()))"
        let capKey = "\(shapeKey)-\(slot.key.zone)"
        if let made = caps[capKey] {
            return made
        }
        let base = shape(named: shapeKey, width: slot.width, radius: radius)
        // 複製出來的跟原本那個共用頂點資料，材質可以各放各的
        let made = (base.copy() as? SCNGeometry) ?? base
        if let material = zoneMaterials[slot.key.zone] {
            made.materials = [material]
        }
        caps[capKey] = made
        return made
    }

    private func shape(named name: String, width: CGFloat, radius: CGFloat) -> SCNGeometry {
        if let made = shapes[name] {
            return made
        }
        let size = CGSize(width: width, height: Parts.keyHeight)
        let made = Parts.slab(size: size, radius: radius, depth: Parts.keyDepth, chamfer: Parts.keyChamfer)
        shapes[name] = made
        return made
    }

    /// 鍵帽、底板的材質：不反光，顏色就是主題的顏色乘上燈光
    private static func solidMaterial() -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .lambert
        material.locksAmbientWithDiffuse = true
        return material
    }

    /// 鍵面字的材質：不吃燈光（字的顏色不隨角度變），貼圖是白字，顏色用 multiply 乘上去
    private static func labelMaterial() -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .constant
        // constant 算的是「ambient × 環境光 + diffuse」，ambient 預設又跟著 diffuse 走：
        // 不拆開的話環境光（0.62）會再加一次，字比主題的字色亮六成
        material.locksAmbientWithDiffuse = false
        material.ambient.contents = UIColor.black
        material.blendMode = .alpha
        material.writesToDepthBuffer = false
        // 斜著看時貼圖會被壓扁，開多層取樣才不會閃、不會糊
        material.diffuse.mipFilter = .linear
        return material
    }
}
