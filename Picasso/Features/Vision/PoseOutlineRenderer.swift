import Vision
import UIKit

// MARK: - Data Container
struct PoseObservations {
    var body: VNHumanBodyPoseObservation?
    var face: VNFaceObservation?
    var leftHand: VNHumanHandPoseObservation?
    var rightHand: VNHumanHandPoseObservation?
}

// MARK: - Inferred Limb (untuk organ yang occluded / tersembunyi)
private struct InferredLimb {
    let hip: CGPoint
    let knee: CGPoint
    let ankle: CGPoint
    /// true = hasil inferensi (occluded), false = deteksi langsung
    let isInferred: Bool
}

// MARK: - Inferred Arm (untuk lengan yang occluded / tersembunyi)
private struct InferredArm {
    let shoulder: CGPoint
    let elbow: CGPoint
    let wrist: CGPoint
    /// true = hasil inferensi (occluded), false = deteksi langsung
    let isInferred: Bool
}

// MARK: - Main Renderer
struct PoseOutlineRenderer {
    // Koneksi jari: thumb, index, middle, ring, little
    static let fingerConnections: [(VNHumanHandPoseObservation.JointName, VNHumanHandPoseObservation.JointName)] = [
        (.wrist, .thumbCMC), (.thumbCMC, .thumbMP), (.thumbMP, .thumbIP), (.thumbIP, .thumbTip),
        (.wrist, .indexMCP), (.indexMCP, .indexPIP), (.indexPIP, .indexDIP), (.indexDIP, .indexTip),
        (.wrist, .middleMCP), (.middleMCP, .middlePIP), (.middlePIP, .middleDIP), (.middleDIP, .middleTip),
        (.wrist, .ringMCP), (.ringMCP, .ringPIP), (.ringPIP, .ringDIP), (.ringDIP, .ringTip),
        (.wrist, .littleMCP), (.littleMCP, .littlePIP), (.littlePIP, .littleDIP), (.littleDIP, .littleTip),
        (.indexMCP, .middleMCP), (.middleMCP, .ringMCP), (.ringMCP, .littleMCP)
    ]

    static func transform(image: UIImage, completion: @escaping (UIImage?) -> Void) {
        guard let cgImage = image.cgImage else { completion(nil); return }

        var observations = PoseObservations()
        let group = DispatchGroup()
        let lock = NSLock()

        group.enter()
        let bodyReq = VNDetectHumanBodyPoseRequest { req, _ in
            lock.lock()
            observations.body = (req.results as? [VNHumanBodyPoseObservation])?.first
            lock.unlock()
            group.leave()
        }

        group.enter()
        let faceReq = VNDetectFaceLandmarksRequest { req, _ in
            lock.lock()
            observations.face = (req.results as? [VNFaceObservation])?.first
            lock.unlock()
            group.leave()
        }

        group.enter()
        let handReq = VNDetectHumanHandPoseRequest { req, _ in
            let hands = req.results as? [VNHumanHandPoseObservation] ?? []
            lock.lock()
            for hand in hands {
                if hand.chirality == .left { observations.leftHand = hand }
                if hand.chirality == .right { observations.rightHand = hand }
            }
            if observations.leftHand == nil && observations.rightHand == nil {
                observations.leftHand = hands.first
                observations.rightHand = hands.count > 1 ? hands[1] : nil
            }
            lock.unlock()
            group.leave()
        }
        handReq.maximumHandCount = 2

        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        DispatchQueue.global(qos: .userInitiated).async {
            try? handler.perform([bodyReq, faceReq, handReq])
        }

        group.notify(queue: .main) {
            if let rendered = self.render(observations: observations, imageSize: image.size) {
                completion(self.centerAndCrop(rendered))
            } else {
                completion(nil)
            }
        }
    }

    static func render(observations: PoseObservations, imageSize: CGSize) -> UIImage? {
        let renderer = UIGraphicsImageRenderer(size: imageSize)
        let result = renderer.image { ctx in
            let cgCtx = ctx.cgContext
            cgCtx.setFillColor(UIColor.white.cgColor)
            cgCtx.fill(CGRect(origin: .zero, size: imageSize))

            drawBody(observations.body, in: cgCtx, size: imageSize)
            drawFace(observations.face, bodyObs: observations.body, in: cgCtx, size: imageSize)
            drawFlowGuides(faceObs: observations.face, bodyObs: observations.body, in: cgCtx, size: imageSize)

            if let bodyObs = observations.body, let allJoints = try? bodyObs.recognizedPoints(.all) {
                func bodyPt(_ joint: VNHumanBodyPoseObservation.JointName) -> CGPoint? {
                    guard let p = allJoints[joint], p.confidence > 0.3 else { return nil }
                    return CGPoint(x: p.location.x * imageSize.width,
                                   y: (1 - p.location.y) * imageSize.height)
                }

                drawHand(observations.leftHand,
                         wristFallback: bodyPt(.leftWrist),
                         elbowFallback: bodyPt(.leftElbow),
                         isInferred: false,
                         in: cgCtx, size: imageSize)
                drawHand(observations.rightHand,
                         wristFallback: bodyPt(.rightWrist),
                         elbowFallback: bodyPt(.rightElbow),
                         isInferred: false,
                         in: cgCtx, size: imageSize)

                // ── Tangan occluded: jika VNHand tidak terdeteksi
                //    tapi body wrist ada → render sebagai ghost
                let hasLeftHand  = observations.leftHand != nil
                let hasRightHand = observations.rightHand != nil

                if !hasLeftHand, let lw = bodyPt(.leftWrist) {
                    // Render ghost hand jika wrist terdeteksi tapi VNHand tidak ada
                    // (baik karena overlapping maupun karena occluded)
                    drawHand(nil,
                             wristFallback: lw,
                             elbowFallback: bodyPt(.leftElbow),
                             isInferred: true,
                             in: cgCtx, size: imageSize)
                }
                if !hasRightHand, let rw = bodyPt(.rightWrist) {
                    drawHand(nil,
                             wristFallback: rw,
                             elbowFallback: bodyPt(.rightElbow),
                             isInferred: true,
                             in: cgCtx, size: imageSize)
                }

            } else {
                drawHand(observations.leftHand,
                         wristFallback: nil,
                         elbowFallback: nil,
                         isInferred: false,
                         in: cgCtx, size: imageSize)
                drawHand(observations.rightHand,
                         wristFallback: nil,
                         elbowFallback: nil,
                         isInferred: false,
                         in: cgCtx, size: imageSize)
            }
        }
        return result
    }

    /// Crops the rendered image to the bounding box of non-white pixels,
    /// then re-renders it centered with padding — so the pose is always centered in the canvas.
    static func centerAndCrop(_ image: UIImage) -> UIImage {
        guard let cgImage = image.cgImage else { return image }
        let width = cgImage.width
        let height = cgImage.height
        
        guard let data = cgImage.dataProvider?.data,
              let ptr = CFDataGetBytePtr(data) else { return image }
        
        let bytesPerPixel = cgImage.bitsPerPixel / 8
        let bytesPerRow = cgImage.bytesPerRow
        
        // Find bounding box of non-white pixels
        var minX = width, minY = height, maxX = 0, maxY = 0
        let whiteThreshold: UInt8 = 245  // near-white threshold
        
        // Sample every 2nd pixel for performance on large images
        let step = max(1, min(width, height) / 500)
        
        for y in stride(from: 0, to: height, by: step) {
            for x in stride(from: 0, to: width, by: step) {
                let offset = y * bytesPerRow + x * bytesPerPixel
                let r = ptr[offset]
                let g = ptr[offset + 1]
                let b = ptr[offset + 2]
                
                if r < whiteThreshold || g < whiteThreshold || b < whiteThreshold {
                    if x < minX { minX = x }
                    if y < minY { minY = y }
                    if x > maxX { maxX = x }
                    if y > maxY { maxY = y }
                }
            }
        }
        
        // No content found
        guard minX < maxX, minY < maxY else { return image }
        
        // Add padding (10% of content size)
        let contentWidth = CGFloat(maxX - minX)
        let contentHeight = CGFloat(maxY - minY)
        let padding = max(contentWidth, contentHeight) * 0.12
        
        let cropRect = CGRect(
            x: max(0, CGFloat(minX) - padding),
            y: max(0, CGFloat(minY) - padding),
            width: min(CGFloat(width) - CGFloat(minX) + padding, contentWidth + padding * 2),
            height: min(CGFloat(height) - CGFloat(minY) + padding, contentHeight + padding * 2)
        )
        
        // Make the output square-ish (use the larger dimension) for a nicer canvas fit
        let maxDim = max(cropRect.width, cropRect.height)
        let outputSize = CGSize(width: maxDim, height: maxDim)
        
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: outputSize, format: format)
        
        return renderer.image { _ in
            UIColor.white.setFill()
            UIRectFill(CGRect(origin: .zero, size: outputSize))
            
            // Center the cropped content
            let drawX = (outputSize.width - cropRect.width) / 2
            let drawY = (outputSize.height - cropRect.height) / 2
            
            if let cropped = cgImage.cropping(to: cropRect) {
                UIImage(cgImage: cropped).draw(in: CGRect(
                    x: drawX, y: drawY,
                    width: cropRect.width, height: cropRect.height
                ))
            }
        }
    }

    // MARK: - Draw Body
    private static func drawBody(
        _ obs: VNHumanBodyPoseObservation?,
        in ctx: CGContext,
        size: CGSize
    ) {
        guard let obs, let allJoints = try? obs.recognizedPoints(.all) else { return }

        let threshold: Float = 0.3
        func pt(_ joint: VNHumanBodyPoseObservation.JointName) -> CGPoint? {
            guard let p = allJoints[joint], p.confidence >= threshold else { return nil }
            return CGPoint(x: p.location.x * size.width,
                           y: (1 - p.location.y) * size.height)
        }
        // Threshold lebih rendah untuk joint yang mungkin occluded
        func ptLow(_ joint: VNHumanBodyPoseObservation.JointName) -> CGPoint? {
            guard let p = allJoints[joint], p.confidence >= 0.15 else { return nil }
            return CGPoint(x: p.location.x * size.width,
                           y: (1 - p.location.y) * size.height)
        }

        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.setStrokeColor(UIColor.black.cgColor)

        // Get main joints with fallbacks
        var ls = pt(.leftShoulder) ?? ptLow(.leftShoulder)
        var rs = pt(.rightShoulder) ?? ptLow(.rightShoulder)
        var lh = pt(.leftHip) ?? ptLow(.leftHip)
        var rh = pt(.rightHip) ?? ptLow(.rightHip)
        let neck = pt(.neck) ?? ptLow(.neck)

        // For side profiles or yoga, if one side is completely missing, infer it from the other
        if ls == nil && rs != nil { ls = rs }
        if rs == nil && ls != nil { rs = ls }
        if lh == nil && rh != nil { lh = rh }
        if rh == nil && lh != nil { rh = lh }
        
        var bodyScale: CGFloat = 100 // Default fallback

        if let lsUnwrapped = ls,
           let rsUnwrapped = rs,
           let lhUnwrapped = lh,
           let rhUnwrapped = rh {
            
            // Calculate bodyScale for consistent limb volume regardless of foreshortening
            let shoulderDist = distance(lsUnwrapped, rsUnwrapped)
            let hipDist = distance(lhUnwrapped, rhUnwrapped)
            let torsoHeight = distance(midpoint(lsUnwrapped, rsUnwrapped), midpoint(lhUnwrapped, rhUnwrapped))
            
            // If side profile, shoulderDist is small. Use torsoHeight as fallback.
            bodyScale = max(max(shoulderDist, hipDist), torsoHeight * 0.4)
            if bodyScale < 10 { bodyScale = torsoHeight * 0.4 } // Safeguard
            if bodyScale < 10 { bodyScale = 100 }
            
            let torso = makeTorsoShell(ls: lsUnwrapped, rs: rsUnwrapped, lh: lhUnwrapped, rh: rhUnwrapped)
            drawTorso(torso, in: ctx)
            drawPelvis(torso, in: ctx)

            if let neckUnwrapped = neck {
                drawNeckConnection(neck: neckUnwrapped, torso: torso, in: ctx)
            }
        }

        let leftArm  = inferArm(side: .left, allJoints: allJoints, pt: pt, ptLow: ptLow, size: size)
        let rightArm = inferArm(side: .right, allJoints: allJoints, pt: pt, ptLow: ptLow, size: size)

        if let arm = leftArm {
            drawArmVolume(shoulder: arm.shoulder, elbow: arm.elbow, wrist: arm.wrist,
                          side: .left, bodyScale: bodyScale, isInferred: arm.isInferred, in: ctx)
        }
        if let arm = rightArm {
            drawArmVolume(shoulder: arm.shoulder, elbow: arm.elbow, wrist: arm.wrist,
                          side: .right, bodyScale: bodyScale, isInferred: arm.isInferred, in: ctx)
        }

        let leftLimb  = inferLeg(side: .left,  allJoints: allJoints, pt: pt, ptLow: ptLow, size: size)
        let rightLimb = inferLeg(side: .right, allJoints: allJoints, pt: pt, ptLow: ptLow, size: size)

        if let limb = leftLimb {
            drawLegVolume(hip: limb.hip, knee: limb.knee, ankle: limb.ankle,
                          side: .left, bodyScale: bodyScale, isInferred: limb.isInferred, in: ctx)
        }
        if let limb = rightLimb {
            drawLegVolume(hip: limb.hip, knee: limb.knee, ankle: limb.ankle,
                          side: .right, bodyScale: bodyScale, isInferred: limb.isInferred, in: ctx)
        }

        drawFootHints(allJoints: allJoints, in: ctx, size: size)
        drawJointHints(allJoints: allJoints, in: ctx, size: size)
    }

    // MARK: - Occlusion Inference: Kaki
    private static func inferLeg(
        side: BodySide,
        allJoints: [VNHumanBodyPoseObservation.JointName: VNRecognizedPoint],
        pt: (VNHumanBodyPoseObservation.JointName) -> CGPoint?,
        ptLow: (VNHumanBodyPoseObservation.JointName) -> CGPoint?,
        size: CGSize
    ) -> InferredLimb? {

        let hipJoint:   VNHumanBodyPoseObservation.JointName = side == .left ? .leftHip   : .rightHip
        let kneeJoint:  VNHumanBodyPoseObservation.JointName = side == .left ? .leftKnee  : .rightKnee
        let ankleJoint: VNHumanBodyPoseObservation.JointName = side == .left ? .leftAnkle : .rightAnkle

        // Kasus 1: semua joint terdeteksi normal
        if let hip = pt(hipJoint), let knee = pt(kneeJoint), let ankle = pt(ankleJoint) {
            return InferredLimb(hip: hip, knee: knee, ankle: ankle, isInferred: false)
        }

        // Kasus 2: hip ada tapi knee/ankle tidak terdeteksi → coba confidence rendah
        if let hip = pt(hipJoint) ?? ptLow(hipJoint) {
            if let knee = ptLow(kneeJoint), let ankle = ptLow(ankleJoint) {
                return InferredLimb(hip: hip, knee: knee, ankle: ankle, isInferred: false)
            }
        }

        // Jika benar-benar occluded, tidak perlu inferensi mirroring/hantu yang malah merusak gambar.
        return nil
    }

    /// Deteksi apakah pose kemungkinan duduk bersila berdasarkan geometri joint
    private static func detectSittingPose(
        hip: CGPoint,
        oppHip: CGPoint,
        oppKnee: CGPoint,
        oppAnkle: CGPoint
    ) -> Bool {
        // Kaki yang terdeteksi: knee tidak jauh di bawah hip (terlipat ke samping)
        let kneeDropRatio = (oppKnee.y - oppHip.y) / max(distance(hip, oppHip), 1)
        // Ankle tidak jauh di bawah knee
        let ankleDropRatio = (oppAnkle.y - oppKnee.y) / max(distance(hip, oppHip), 1)

        // Pose duduk: knee dan ankle relatif dekat secara vertikal dengan hip
        // (kneeDropRatio kecil = kaki terlipat, bukan berdiri tegak)
        return kneeDropRatio < 0.9 && ankleDropRatio < 0.8
    }

    private static func inferArm(
        side: BodySide,
        allJoints: [VNHumanBodyPoseObservation.JointName: VNRecognizedPoint],
        pt: (VNHumanBodyPoseObservation.JointName) -> CGPoint?,
        ptLow: (VNHumanBodyPoseObservation.JointName) -> CGPoint?,
        size: CGSize
    ) -> InferredArm? {
        let shoulderJoint: VNHumanBodyPoseObservation.JointName = side == .left ? .leftShoulder : .rightShoulder
        let elbowJoint:    VNHumanBodyPoseObservation.JointName = side == .left ? .leftElbow    : .rightElbow
        let wristJoint:    VNHumanBodyPoseObservation.JointName = side == .left ? .leftWrist    : .rightWrist

        // Kasus 1: semua joint terdeteksi normal
        if let shoulder = pt(shoulderJoint), let elbow = pt(elbowJoint), let wrist = pt(wristJoint) {
            return InferredArm(shoulder: shoulder, elbow: elbow, wrist: wrist, isInferred: false)
        }

        // Kasus 2: shoulder ada tapi elbow/wrist tidak terdeteksi → coba confidence rendah
        if let shoulder = pt(shoulderJoint) ?? ptLow(shoulderJoint) {
            if let elbow = ptLow(elbowJoint), let wrist = ptLow(wristJoint) {
                return InferredArm(shoulder: shoulder, elbow: elbow, wrist: wrist, isInferred: false)
            }
        }

        // Jika benar-benar occluded, tidak perlu inferensi yang menghasilkan lengan hantu di tengah badan.
        return nil
    }

    private enum BodySide {
        case left
        case right
    }

    private struct TorsoShell {
        let shoulderCenter: CGPoint
        let hipCenter: CGPoint
        let shoulderAxis: CGPoint
        let torsoAxis: CGPoint
        let shoulderSpan: CGFloat
        let hipSpan: CGFloat
        let torsoHeight: CGFloat
        let topLeft: CGPoint
        let topRight: CGPoint
        let ribLeft: CGPoint
        let ribRight: CGPoint
        let waistLeft: CGPoint
        let waistRight: CGPoint
        let hipLeft: CGPoint
        let hipRight: CGPoint
        let crotch: CGPoint
    }

    private static func makeTorsoShell(
        ls: CGPoint,
        rs: CGPoint,
        lh: CGPoint,
        rh: CGPoint
    ) -> TorsoShell {
        let shoulderCenter = midpoint(ls, rs)
        let hipCenter = midpoint(lh, rh)
        let shoulderAxis = normalized(rs - ls)
        let torsoVector = hipCenter - shoulderCenter
        let torsoAxis = normalized(torsoVector)
        let shoulderSpan = max(distance(ls, rs), 1)
        let hipSpan = max(distance(lh, rh), 1)
        let torsoHeight = max(length(torsoVector), 1)

        let topLeft = ls + torsoAxis * (torsoHeight * 0.05) + shoulderAxis * (shoulderSpan * 0.07)
        let topRight = rs + torsoAxis * (torsoHeight * 0.05) - shoulderAxis * (shoulderSpan * 0.07)

        let ribCenter = shoulderCenter + torsoAxis * (torsoHeight * 0.58)
        let ribHalf = shoulderSpan * 0.27
        let ribLeft = ribCenter - shoulderAxis * ribHalf
        let ribRight = ribCenter + shoulderAxis * ribHalf

        let waistCenter = shoulderCenter + torsoAxis * (torsoHeight * 0.72)
        let waistHalf = max(shoulderSpan * 0.16, hipSpan * 0.15)
        let waistLeft = waistCenter - shoulderAxis * waistHalf
        let waistRight = waistCenter + shoulderAxis * waistHalf

        let hipLeft = lh + shoulderAxis * (hipSpan * 0.05) - torsoAxis * (torsoHeight * 0.02)
        let hipRight = rh - shoulderAxis * (hipSpan * 0.05) - torsoAxis * (torsoHeight * 0.02)
        let crotch = hipCenter + torsoAxis * max(hipSpan * 0.30, torsoHeight * 0.20)

        return TorsoShell(
            shoulderCenter: shoulderCenter,
            hipCenter: hipCenter,
            shoulderAxis: shoulderAxis,
            torsoAxis: torsoAxis,
            shoulderSpan: shoulderSpan,
            hipSpan: hipSpan,
            torsoHeight: torsoHeight,
            topLeft: topLeft,
            topRight: topRight,
            ribLeft: ribLeft,
            ribRight: ribRight,
            waistLeft: waistLeft,
            waistRight: waistRight,
            hipLeft: hipLeft,
            hipRight: hipRight,
            crotch: crotch
        )
    }

    private static func drawTorso(
        _ torso: TorsoShell,
        in ctx: CGContext
    ) {
        let ribCenter = midpoint(torso.ribLeft, torso.ribRight)
        let topCenter = midpoint(torso.topLeft, torso.topRight)
        let waistCenter = midpoint(torso.waistLeft, torso.waistRight)

        let path = UIBezierPath()
        path.move(to: torso.topLeft)
        path.addCurve(
            to: torso.topRight,
            controlPoint1: torso.topLeft + torso.shoulderAxis * (torso.shoulderSpan * 0.22) - torso.torsoAxis * (torso.torsoHeight * 0.08),
            controlPoint2: torso.topRight - torso.shoulderAxis * (torso.shoulderSpan * 0.22) - torso.torsoAxis * (torso.torsoHeight * 0.07)
        )
        path.addCurve(
            to: torso.ribRight,
            controlPoint1: torso.topRight + torso.shoulderAxis * (torso.shoulderSpan * 0.08) + torso.torsoAxis * (torso.torsoHeight * 0.18),
            controlPoint2: torso.ribRight + torso.shoulderAxis * (torso.shoulderSpan * 0.05) - torso.torsoAxis * (torso.torsoHeight * 0.10)
        )
        path.addQuadCurve(
            to: torso.ribLeft,
            controlPoint: ribCenter + torso.torsoAxis * (torso.torsoHeight * 0.12)
        )
        path.addCurve(
            to: torso.topLeft,
            controlPoint1: torso.ribLeft - torso.shoulderAxis * (torso.shoulderSpan * 0.05) - torso.torsoAxis * (torso.torsoHeight * 0.10),
            controlPoint2: torso.topLeft - torso.shoulderAxis * (torso.shoulderSpan * 0.08) + torso.torsoAxis * (torso.torsoHeight * 0.18)
        )
        path.close()

        ctx.addPath(path.cgPath)
        ctx.setFillColor(UIColor.white.cgColor)
        ctx.setLineWidth(2.6)
        ctx.drawPath(using: .fillStroke)

        let shoulderBand = UIBezierPath()
        shoulderBand.move(to: torso.topLeft + torso.shoulderAxis * (torso.shoulderSpan * 0.12))
        shoulderBand.addQuadCurve(
            to: torso.topRight - torso.shoulderAxis * (torso.shoulderSpan * 0.12),
            controlPoint: topCenter - torso.torsoAxis * (torso.torsoHeight * 0.03)
        )
        drawConstructionPath(shoulderBand, in: ctx, alpha: 0.28, lineWidth: 1.1)

        let ribBand = UIBezierPath()
        ribBand.move(to: lerp(torso.topLeft, torso.ribLeft, 0.76))
        ribBand.addQuadCurve(
            to: lerp(torso.topRight, torso.ribRight, 0.76),
            controlPoint: ribCenter + torso.torsoAxis * (torso.torsoHeight * 0.05)
        )
        drawConstructionPath(ribBand, in: ctx, alpha: 0.22, lineWidth: 1.0)

        let flowOffset = dot(torso.hipCenter - torso.shoulderCenter, torso.shoulderAxis) * 0.18
        let centerLine = UIBezierPath()
        centerLine.move(to: topCenter)
        centerLine.addCurve(
            to: waistCenter,
            controlPoint1: topCenter + torso.torsoAxis * (torso.torsoHeight * 0.20) + torso.shoulderAxis * flowOffset,
            controlPoint2: waistCenter - torso.torsoAxis * (torso.torsoHeight * 0.10) + torso.shoulderAxis * flowOffset
        )
        drawConstructionPath(centerLine, in: ctx, alpha: 0.21, lineWidth: 1.18)
    }

    private static func drawPelvis(
        _ torso: TorsoShell,
        in ctx: CGContext
    ) {
        let waistCenter = midpoint(torso.waistLeft, torso.waistRight)
        let hipCenter = midpoint(torso.hipLeft, torso.hipRight)

        let path = UIBezierPath()
        path.move(to: torso.waistLeft)
        path.addQuadCurve(
            to: torso.waistRight,
            controlPoint: waistCenter - torso.torsoAxis * (torso.torsoHeight * 0.05)
        )
        path.addCurve(
            to: torso.hipRight,
            controlPoint1: torso.waistRight + torso.shoulderAxis * (torso.hipSpan * 0.08) + torso.torsoAxis * (torso.torsoHeight * 0.08),
            controlPoint2: torso.hipRight + torso.shoulderAxis * (torso.hipSpan * 0.03) - torso.torsoAxis * (torso.torsoHeight * 0.02)
        )
        path.addQuadCurve(
            to: torso.crotch,
            controlPoint: torso.hipRight - torso.shoulderAxis * (torso.hipSpan * 0.20) + torso.torsoAxis * (torso.torsoHeight * 0.22)
        )
        path.addQuadCurve(
            to: torso.hipLeft,
            controlPoint: torso.hipLeft + torso.shoulderAxis * (torso.hipSpan * 0.20) + torso.torsoAxis * (torso.torsoHeight * 0.22)
        )
        path.addCurve(
            to: torso.waistLeft,
            controlPoint1: torso.hipLeft - torso.shoulderAxis * (torso.hipSpan * 0.03) - torso.torsoAxis * (torso.torsoHeight * 0.02),
            controlPoint2: torso.waistLeft - torso.shoulderAxis * (torso.hipSpan * 0.08) + torso.torsoAxis * (torso.torsoHeight * 0.08)
        )
        path.close()

        ctx.addPath(path.cgPath)
        ctx.setFillColor(UIColor.white.cgColor)
        ctx.setLineWidth(2.3)
        ctx.drawPath(using: .fillStroke)

        let waistBand = UIBezierPath()
        waistBand.move(to: torso.waistLeft)
        waistBand.addQuadCurve(
            to: torso.waistRight,
            controlPoint: waistCenter + torso.torsoAxis * (torso.torsoHeight * 0.08)
        )
        drawConstructionPath(waistBand, in: ctx, alpha: 0.24, lineWidth: 1.0)

        let hipBand = UIBezierPath()
        hipBand.move(to: torso.hipLeft + torso.shoulderAxis * (torso.hipSpan * 0.10))
        hipBand.addQuadCurve(
            to: torso.hipRight - torso.shoulderAxis * (torso.hipSpan * 0.10),
            controlPoint: hipCenter - torso.torsoAxis * (torso.torsoHeight * 0.08)
        )
        drawConstructionPath(hipBand, in: ctx, alpha: 0.20, lineWidth: 0.95)

        let seamLine = UIBezierPath()
        seamLine.move(to: waistCenter + torso.torsoAxis * (torso.torsoHeight * 0.04))
        seamLine.addQuadCurve(
            to: torso.crotch,
            controlPoint: hipCenter + torso.torsoAxis * (torso.torsoHeight * 0.10)
        )
        drawConstructionPath(seamLine, in: ctx, alpha: 0.19, lineWidth: 0.92)
    }

    private static func drawNeckConnection(
        neck: CGPoint,
        torso: TorsoShell,
        in ctx: CGContext
    ) {
        let topCenter = midpoint(torso.topLeft, torso.topRight)
        let neckHalf = torso.shoulderSpan * 0.07
        let neckLeft = neck - torso.shoulderAxis * neckHalf + torso.torsoAxis * (torso.torsoHeight * 0.03)
        let neckRight = neck + torso.shoulderAxis * neckHalf + torso.torsoAxis * (torso.torsoHeight * 0.03)
        let baseLeft = topCenter - torso.shoulderAxis * (neckHalf * 0.92)
        let baseRight = topCenter + torso.shoulderAxis * (neckHalf * 0.92)

        let neckPath = UIBezierPath()
        neckPath.move(to: baseLeft)
        neckPath.addLine(to: neckLeft)
        neckPath.move(to: baseRight)
        neckPath.addLine(to: neckRight)

        ctx.addPath(neckPath.cgPath)
        ctx.setStrokeColor(UIColor.black.withAlphaComponent(0.45).cgColor)
        ctx.setLineWidth(1.25)
        ctx.strokePath()
        ctx.setStrokeColor(UIColor.black.cgColor)
    }

    private static func drawArmVolume(
        shoulder: CGPoint?,
        elbow: CGPoint?,
        wrist: CGPoint?,
        side: BodySide,
        bodyScale: CGFloat,
        isInferred: Bool = false,
        in ctx: CGContext
    ) {
        guard let shoulder, let elbow, let wrist else { return }

        let upperLen = distance(shoulder, elbow)
        let lowerLen = distance(elbow, wrist)
        guard upperLen > 0, lowerLen > 0 else { return }

        let upperDir = normalized(elbow - shoulder)
        let lowerDir = normalized(wrist - elbow)
        let upperNormal = perpendicular(upperDir)
        let lowerNormal = perpendicular(lowerDir)
        let sideSign: CGFloat = side == .left ? -1 : 1
        let blendedElbowNormal = normalized(upperNormal + lowerNormal)
        let elbowNormal = length(blendedElbowNormal) > 0.0001 ? blendedElbowNormal : upperNormal

        // Thickness independent of limb length
        let armThickness = max(bodyScale * 0.16, 12.0)
        let wristThickness = armThickness * 0.65

        let shoulderOuter = shoulder + upperNormal * (armThickness * sideSign)
        let shoulderInner = shoulder - upperNormal * (armThickness * 0.7 * sideSign)
        let elbowOuter = elbow + elbowNormal * (armThickness * 0.8 * sideSign)
        let elbowInner = elbow - elbowNormal * (armThickness * 0.6 * sideSign)
        let wristOuter = wrist + lowerNormal * (wristThickness * sideSign)
        let wristInner = wrist - lowerNormal * (wristThickness * 0.8 * sideSign)

        let bicepBulge = midpoint(shoulder, elbow) + upperNormal * (armThickness * 1.1 * sideSign)
        let forearmCurve = midpoint(elbow, wrist) + lowerNormal * (armThickness * 0.7 * sideSign)
        let innerForearm = midpoint(elbowInner, wristInner) - lowerNormal * (armThickness * 0.2 * sideSign)
        let tricepGuide = midpoint(shoulderInner, elbowInner) - upperNormal * (armThickness * 0.2 * sideSign)

        let path = UIBezierPath()
        path.move(to: shoulderInner)
        // Rounded cap for shoulder
        path.addQuadCurve(to: shoulderOuter, controlPoint: shoulder - upperDir * (armThickness * 1.5))
        
        path.addQuadCurve(to: elbowOuter, controlPoint: bicepBulge)
        path.addQuadCurve(to: wristOuter, controlPoint: forearmCurve)
        
        // Rounded cap for wrist
        path.addQuadCurve(to: wristInner, controlPoint: wrist + lowerDir * (wristThickness * 1.5))
        
        path.addQuadCurve(to: elbowInner, controlPoint: innerForearm)
        path.addQuadCurve(to: shoulderInner, controlPoint: tricepGuide)
        path.close()

        ctx.addPath(path.cgPath)

        if isInferred {
            ctx.setFillColor(UIColor.white.withAlphaComponent(0.0).cgColor)
            ctx.setStrokeColor(UIColor.black.withAlphaComponent(0.30).cgColor)
            ctx.setLineWidth(1.4)
            ctx.setLineDash(phase: 0, lengths: [5, 4])
            ctx.drawPath(using: .fillStroke)
            ctx.setLineDash(phase: 0, lengths: [])
            ctx.setStrokeColor(UIColor.black.cgColor)
        } else {
            ctx.setFillColor(UIColor.white.cgColor)
            ctx.setLineWidth(2.0)
            ctx.drawPath(using: .fillStroke)

            drawJointEllipse(center: shoulder, axis: upperDir,
                             majorRadius: armThickness * 0.6, minorRadius: armThickness * 0.4,
                             fillWhite: true, strokeAlpha: 0.46, lineWidth: 1.0, in: ctx)
            drawJointEllipse(center: elbow, axis: upperDir + lowerDir,
                             majorRadius: armThickness * 0.5, minorRadius: armThickness * 0.35,
                             fillWhite: true, strokeAlpha: 0.42, lineWidth: 0.95, in: ctx)
            drawJointEllipse(center: wrist, axis: lowerDir,
                             majorRadius: wristThickness * 0.6, minorRadius: wristThickness * 0.4,
                             fillWhite: true, strokeAlpha: 0.34, lineWidth: 0.85, in: ctx)

            let centerGuide = UIBezierPath()
            centerGuide.move(to: shoulder + upperDir * (armThickness * 0.8))
            centerGuide.addQuadCurve(
                to: wrist - lowerDir * (wristThickness * 0.8),
                controlPoint: elbow + elbowNormal * (armThickness * 0.2 * sideSign)
            )
            drawConstructionPath(centerGuide, in: ctx, alpha: 0.13, lineWidth: 0.85)

            drawJointEllipse(center: midpoint(shoulder, elbow), axis: upperDir,
                             majorRadius: armThickness * 0.6, minorRadius: armThickness * 0.2,
                             fillWhite: false, strokeAlpha: 0.10, lineWidth: 0.75, in: ctx)
            drawJointEllipse(center: midpoint(elbow, wrist), axis: lowerDir,
                             majorRadius: armThickness * 0.45, minorRadius: armThickness * 0.2,
                             fillWhite: false, strokeAlpha: 0.10, lineWidth: 0.75, in: ctx)
        }
    }

    // MARK: - Draw Leg Volume (dengan dukungan isInferred)
    private static func drawLegVolume(
        hip: CGPoint?,
        knee: CGPoint?,
        ankle: CGPoint?,
        side: BodySide,
        bodyScale: CGFloat,
        isInferred: Bool = false,
        in ctx: CGContext
    ) {
        guard let hip, let knee, let ankle else { return }

        let thighLen = distance(hip, knee)
        let calfLen = distance(knee, ankle)
        guard thighLen > 0, calfLen > 0 else { return }

        let thighDir = normalized(knee - hip)
        let calfDir = normalized(ankle - knee)
        let thighNormal = perpendicular(thighDir)
        let calfNormal = perpendicular(calfDir)
        let sideSign: CGFloat = side == .left ? -1 : 1
        let blendedKneeNormal = normalized(thighNormal + calfNormal)
        let kneeNormal = length(blendedKneeNormal) > 0.0001 ? blendedKneeNormal : thighNormal

        // Thickness independent of limb length
        let legThickness = max(bodyScale * 0.19, 14.0)
        let ankleThickness = legThickness * 0.65

        let hipOuter    = hip + thighNormal * (legThickness * sideSign)
        let hipInner    = hip - thighNormal * (legThickness * 0.6 * sideSign)
        let kneeOuter   = knee + kneeNormal * (legThickness * 0.8 * sideSign)
        let kneeInner   = knee - kneeNormal * (legThickness * 0.6 * sideSign)
        let ankleOuter  = ankle + calfNormal * (ankleThickness * sideSign)
        let ankleInner  = ankle - calfNormal * (ankleThickness * 0.8 * sideSign)

        let outerThighPeak   = hip + thighDir * (thighLen * 0.20) + thighNormal * (legThickness * 1.1 * sideSign)
        let outerThighSettle = knee - thighDir * (thighLen * 0.23) + kneeNormal * (legThickness * 0.7 * sideSign)
        let innerThighPeak   = hip + thighDir * (thighLen * 0.15) - thighNormal * (legThickness * 0.2 * sideSign)
        let innerThighSettle = knee - thighDir * (thighLen * 0.24) - kneeNormal * (legThickness * 0.5 * sideSign)
        let calfBulge  = midpoint(knee, ankle) + calfNormal * (legThickness * 0.8 * sideSign)
        let innerCalf  = midpoint(kneeInner, ankleInner) - calfNormal * (legThickness * 0.3 * sideSign)

        let path = UIBezierPath()
        path.move(to: hipInner)
        // Rounded cap for hip
        path.addQuadCurve(to: hipOuter, controlPoint: hip - thighDir * (legThickness * 1.5))
        
        path.addCurve(to: kneeOuter, controlPoint1: outerThighPeak, controlPoint2: outerThighSettle)
        path.addQuadCurve(to: ankleOuter, controlPoint: calfBulge)
        
        // Rounded cap for ankle
        path.addQuadCurve(to: ankleInner, controlPoint: ankle + calfDir * (ankleThickness * 1.5))
        
        path.addQuadCurve(to: kneeInner, controlPoint: innerCalf)
        path.addCurve(to: hipInner, controlPoint1: innerThighSettle, controlPoint2: innerThighPeak)
        path.close()

        ctx.addPath(path.cgPath)

        if isInferred {
            ctx.setFillColor(UIColor.white.withAlphaComponent(0.0).cgColor)
            ctx.setStrokeColor(UIColor.black.withAlphaComponent(0.30).cgColor)
            ctx.setLineWidth(1.4)
            ctx.setLineDash(phase: 0, lengths: [5, 4])
            ctx.drawPath(using: .fillStroke)
            ctx.setLineDash(phase: 0, lengths: [])
            ctx.setStrokeColor(UIColor.black.cgColor)
        } else {
            ctx.setFillColor(UIColor.white.cgColor)
            ctx.setLineWidth(2.0)
            ctx.drawPath(using: .fillStroke)

            drawJointEllipse(center: knee, axis: thighDir + calfDir,
                             majorRadius: legThickness * 0.55, minorRadius: legThickness * 0.4,
                             fillWhite: true, strokeAlpha: 0.40, lineWidth: 0.95, in: ctx)
            drawJointEllipse(center: ankle, axis: calfDir,
                             majorRadius: ankleThickness * 0.6, minorRadius: ankleThickness * 0.4,
                             fillWhite: true, strokeAlpha: 0.34, lineWidth: 0.8, in: ctx)

            let centerGuide = UIBezierPath()
            centerGuide.move(to: hip + thighDir * (legThickness * 0.8))
            centerGuide.addQuadCurve(
                to: ankle - calfDir * (ankleThickness * 0.8),
                controlPoint: knee + kneeNormal * (legThickness * 0.2 * sideSign)
            )
            drawConstructionPath(centerGuide, in: ctx, alpha: 0.15, lineWidth: 0.95)

            drawJointEllipse(center: midpoint(hip, knee), axis: thighDir,
                             majorRadius: legThickness * 0.65, minorRadius: legThickness * 0.2,
                             fillWhite: false, strokeAlpha: 0.10, lineWidth: 0.75, in: ctx)
            drawJointEllipse(center: midpoint(knee, ankle), axis: calfDir,
                             majorRadius: legThickness * 0.5, minorRadius: legThickness * 0.2,
                             fillWhite: false, strokeAlpha: 0.10, lineWidth: 0.75, in: ctx)
        }
    }

    private static func drawJointHints(
        allJoints: [VNHumanBodyPoseObservation.JointName: VNRecognizedPoint],
        in ctx: CGContext,
        size: CGSize
    ) {
        let threshold: Float = 0.3
        func pt(_ joint: VNHumanBodyPoseObservation.JointName) -> CGPoint? {
            guard let p = allJoints[joint], p.confidence >= threshold else { return nil }
            return CGPoint(x: p.location.x * size.width,
                           y: (1 - p.location.y) * size.height)
        }

        let jointRadius: [VNHumanBodyPoseObservation.JointName: CGFloat] = [
            .neck: 4.2,
            .leftHip: 4.8,
            .rightHip: 4.8
        ]

        for (joint, radius) in jointRadius {
            guard let center = pt(joint) else { continue }
            let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
            ctx.setFillColor(UIColor.white.cgColor)
            ctx.fillEllipse(in: rect)
            ctx.setStrokeColor(UIColor.black.withAlphaComponent(0.38).cgColor)
            ctx.setLineWidth(1.0)
            ctx.strokeEllipse(in: rect)
        }
        ctx.setStrokeColor(UIColor.black.cgColor)
    }

    private static func drawFootHints(
        allJoints: [VNHumanBodyPoseObservation.JointName: VNRecognizedPoint],
        in ctx: CGContext,
        size: CGSize
    ) {
        let threshold: Float = 0.3
        func pt(_ j: VNHumanBodyPoseObservation.JointName) -> CGPoint? {
            guard let p = allJoints[j], p.confidence >= threshold else { return nil }
            return CGPoint(x: p.location.x * size.width, y: (1 - p.location.y) * size.height)
        }

        ctx.setStrokeColor(UIColor.black.cgColor)
        ctx.setLineWidth(1.75)
        ctx.setLineCap(.round)

        let pairs: [(VNHumanBodyPoseObservation.JointName, VNHumanBodyPoseObservation.JointName)] = [
            (.leftKnee, .leftAnkle), (.rightKnee, .rightAnkle)
        ]

        for (kneeJoint, ankleJoint) in pairs {
            guard let knee = pt(kneeJoint), let ankle = pt(ankleJoint) else { continue }

            let leg = ankle - knee
            let legLen = length(leg)
            guard legLen > 0 else { continue }

            let axis = leg / legLen
            var perp = perpendicular(axis)
            let forwardSign: CGFloat = ankleJoint == .leftAnkle ? 1 : -1
            if perp.x * forwardSign < 0 { perp = perp * -1 }

            let footLen = legLen * 0.28
            let heelTop = ankle - perp * (footLen * 0.16) - axis * (legLen * 0.03)
            let collarBack = heelTop - axis * (legLen * 0.04)
            let collarFront = ankle + perp * (footLen * 0.09) - axis * (legLen * 0.035)
            let toeTop = ankle + perp * (footLen * 0.66) + axis * (legLen * 0.01)
            let toeBottom = toeTop + axis * (legLen * 0.11)
            let heelBottom = heelTop + axis * (legLen * 0.11)
            let instep = ankle + perp * (footLen * 0.20) + axis * (legLen * 0.015)
            let outsoleMid = midpoint(heelBottom, toeBottom) + axis * (legLen * 0.012)
            let toeCapStart = ankle + perp * (footLen * 0.46)

            let path = UIBezierPath()
            path.move(to: collarBack)
            path.addQuadCurve(to: collarFront, controlPoint: midpoint(collarBack, collarFront) + perp * (footLen * 0.05))
            path.addQuadCurve(to: toeTop, controlPoint: instep + perp * (footLen * 0.18))
            path.addQuadCurve(to: toeBottom, controlPoint: toeTop + axis * (legLen * 0.06) + perp * (footLen * 0.03))
            path.addQuadCurve(to: heelBottom, controlPoint: outsoleMid)
            path.addQuadCurve(to: collarBack, controlPoint: heelTop + axis * (legLen * 0.04) - perp * (footLen * 0.04))

            ctx.addPath(path.cgPath)
            ctx.setFillColor(UIColor.white.cgColor)
            ctx.drawPath(using: .fillStroke)

            let upperGuide = UIBezierPath()
            upperGuide.move(to: collarFront)
            upperGuide.addQuadCurve(to: toeCapStart, controlPoint: instep + perp * (footLen * 0.10))
            drawConstructionPath(upperGuide, in: ctx, alpha: 0.18, lineWidth: 0.8)

            let toeCap = UIBezierPath()
            toeCap.move(to: toeCapStart)
            toeCap.addQuadCurve(to: toeBottom - axis * (legLen * 0.02), controlPoint: toeTop + axis * (legLen * 0.05))
            drawConstructionPath(toeCap, in: ctx, alpha: 0.18, lineWidth: 0.78)

            let soleGuide = UIBezierPath()
            soleGuide.move(to: heelBottom + perp * (footLen * 0.03))
            soleGuide.addQuadCurve(to: toeBottom - perp * (footLen * 0.05), controlPoint: outsoleMid + axis * (legLen * 0.02))
            drawConstructionPath(soleGuide, in: ctx, alpha: 0.16, lineWidth: 0.75)
        }
    }

    // MARK: - Draw Hand (dengan parameter isInferred untuk tangan occluded)
    private static func drawHand(
        _ obs: VNHumanHandPoseObservation?,
        wristFallback: CGPoint?,
        elbowFallback: CGPoint?,
        isInferred: Bool,
        in ctx: CGContext,
        size: CGSize
    ) {
        // Alpha global dikurangi jika ini tangan yang diinferensikan (occluded)
        let baseAlpha: CGFloat = isInferred ? 0.35 : 1.0

        if let obs, let allPoints = try? obs.recognizedPoints(.all) {
            let threshold: Float = 0.3
            func pt(_ joint: VNHumanHandPoseObservation.JointName) -> CGPoint? {
                guard let p = allPoints[joint], p.confidence >= threshold else { return nil }
                return CGPoint(x: p.location.x * size.width,
                               y: (1 - p.location.y) * size.height)
            }

            ctx.setLineWidth(1.45)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            ctx.setStrokeColor(UIColor.black.withAlphaComponent(0.82 * baseAlpha).cgColor)

            if isInferred {
                // Gambar dengan stroke putus-putus untuk menunjukkan tangan ini occluded
                ctx.setLineDash(phase: 0, lengths: [4, 3])
            }

            drawObservedHandPalm(allPoints: allPoints, size: size, baseAlpha: baseAlpha, in: ctx)

            for (a, b) in fingerConnections {
                guard let from = pt(a), let to = pt(b) else { continue }
                ctx.move(to: from)
                ctx.addLine(to: to)
                ctx.strokePath()
            }

            drawObservedFingerDetails(allPoints: allPoints, size: size, in: ctx)

            if isInferred {
                ctx.setLineDash(phase: 0, lengths: [])
            }

            for (_, p) in allPoints where p.confidence >= threshold {
                let center = CGPoint(x: p.location.x * size.width,
                                     y: (1 - p.location.y) * size.height)
                let r: CGFloat = 2.1
                let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
                ctx.setFillColor(UIColor.white.withAlphaComponent(baseAlpha).cgColor)
                ctx.fillEllipse(in: rect)
                ctx.setStrokeColor(UIColor.black.withAlphaComponent(0.76 * baseAlpha).cgColor)
                ctx.setLineWidth(0.8)
                ctx.strokeEllipse(in: rect)
            }
            ctx.setStrokeColor(UIColor.black.cgColor)
            return
        }

        guard let wrist = wristFallback else { return }

        let direction: CGPoint
        if let elbow = elbowFallback {
            let delta = wrist - elbow
            let len = length(delta)
            direction = len > 0 ? delta / len : CGPoint(x: 0, y: 1)
        } else {
            direction = CGPoint(x: 0, y: 1)
        }

        let handScale: CGFloat
        if let elbow = elbowFallback {
            handScale = distance(elbow, wrist) * 0.45
        } else {
            handScale = 50.0
        }

        let perp = perpendicular(direction)
        ctx.setLineWidth(1.25)
        ctx.setLineCap(.round)
        ctx.setStrokeColor(UIColor.black.withAlphaComponent(0.82 * baseAlpha).cgColor)

        if isInferred {
            ctx.setLineDash(phase: 0, lengths: [4, 3])
        }

        let fingerOffsets: [(lateral: CGFloat, length: CGFloat)] = [
            (-0.35, 1.05), (-0.12, 1.15), (0.12, 1.05), (0.35, 0.85)
        ]

        let mcpBase = wrist + direction * (handScale * 0.45)
        for (lateralOffset, lengthMult) in fingerOffsets {
            let mcp = mcpBase + perp * (handScale * lateralOffset)
            let pip = mcp + direction * (handScale * 0.38 * lengthMult)
            let dip = pip + direction * (handScale * 0.28 * lengthMult)
            let tip = dip + direction * (handScale * 0.22 * lengthMult)

            ctx.move(to: wrist); ctx.addLine(to: mcp); ctx.strokePath()
            ctx.move(to: mcp);   ctx.addLine(to: pip); ctx.strokePath()
            ctx.move(to: pip);   ctx.addLine(to: dip); ctx.strokePath()
            ctx.move(to: dip);   ctx.addLine(to: tip); ctx.strokePath()

            for joint in [mcp, pip, dip] {
                let r: CGFloat = 2.0
                let rect = CGRect(x: joint.x - r, y: joint.y - r, width: r * 2, height: r * 2)
                ctx.setFillColor(UIColor.white.withAlphaComponent(baseAlpha).cgColor)
                ctx.fillEllipse(in: rect)
                ctx.setStrokeColor(UIColor.black.withAlphaComponent(0.72 * baseAlpha).cgColor)
                ctx.setLineWidth(0.7)
                ctx.strokeEllipse(in: rect)
            }

            drawFingerTipCap(tip: tip, previous: dip, scale: handScale * 0.055, alpha: 0.64 * baseAlpha, in: ctx)
        }

        let thumbMcp = wrist + perp * (handScale * -0.5) + direction * (handScale * 0.2)
        let thumbIp  = thumbMcp + perp * (handScale * -0.25) + direction * (handScale * 0.3)
        let thumbTip = thumbIp  + perp * (handScale * -0.15) + direction * (handScale * 0.25)

        if let first = fingerOffsets.first, let last = fingerOffsets.last {
            let mcpFirst = mcpBase + perp * (handScale * first.lateral)
            let mcpLast  = mcpBase + perp * (handScale * last.lateral)
            drawFallbackHandPalm(
                wrist: wrist, thumbMcp: thumbMcp, mcpFirst: mcpFirst, mcpLast: mcpLast,
                direction: direction, perp: perp, handScale: handScale,
                baseAlpha: baseAlpha, in: ctx
            )
        }

        ctx.setLineWidth(1.25)
        ctx.move(to: wrist);    ctx.addLine(to: thumbMcp); ctx.strokePath()
        ctx.move(to: thumbMcp); ctx.addLine(to: thumbIp);  ctx.strokePath()
        ctx.move(to: thumbIp);  ctx.addLine(to: thumbTip); ctx.strokePath()

        drawFingerTipCap(tip: thumbTip, previous: thumbIp, scale: handScale * 0.06, alpha: 0.64 * baseAlpha, in: ctx)

        if let first = fingerOffsets.first, let last = fingerOffsets.last {
            let mcpFirst = mcpBase + perp * (handScale * first.lateral)
            let mcpLast  = mcpBase + perp * (handScale * last.lateral)
            ctx.move(to: mcpFirst); ctx.addLine(to: mcpLast); ctx.strokePath()
        }

        if isInferred {
            ctx.setLineDash(phase: 0, lengths: [])
        }
        ctx.setStrokeColor(UIColor.black.cgColor)
    }

    // MARK: - Draw Face
    private static func drawFace(
        _ faceObs: VNFaceObservation?,
        bodyObs: VNHumanBodyPoseObservation?,
        in ctx: CGContext,
        size: CGSize
    ) {
        ctx.setStrokeColor(UIColor.black.cgColor)
        ctx.setLineWidth(2.1)

        if let face = faceObs {
            let bb = face.boundingBox
            let faceRect = CGRect(
                x: bb.origin.x * size.width,
                y: (1 - bb.origin.y - bb.height) * size.height,
                width: bb.width * size.width,
                height: bb.height * size.height
            )

            ctx.setFillColor(UIColor.white.cgColor)
            ctx.fillEllipse(in: faceRect)
            ctx.strokeEllipse(in: faceRect)
            drawHeadConstruction(in: ctx, faceRect: faceRect)

            if let landmarks = face.landmarks {
                // Hanya faceContour untuk outline wajah, tidak perlu detail mata/hidung/mulut
                drawFaceLandmarkRegion(landmarks.faceContour, in: ctx, faceRect: faceRect, closed: false, lineWidth: 2.24, alpha: 0.40)
            }
        } else if let bodyObs,
                  let allJoints = try? bodyObs.recognizedPoints(.all),
                  let neck = allJoints[.neck], neck.confidence > 0.4,
                  let nose = allJoints[.nose], nose.confidence > 0.4 {
            let neckPt = CGPoint(x: neck.location.x * size.width, y: (1 - neck.location.y) * size.height)
            let nosePt = CGPoint(x: nose.location.x * size.width, y: (1 - nose.location.y) * size.height)
            let headH = abs(neckPt.y - nosePt.y) * 1.6
            let headW = headH * 0.75
            let centerX = (neckPt.x + nosePt.x) / 2
            let topY = min(neckPt.y, nosePt.y) - headH * 0.25
            let faceRect = CGRect(x: centerX - headW / 2, y: topY, width: headW, height: headH)
            ctx.setFillColor(UIColor.white.cgColor)
            ctx.fillEllipse(in: faceRect)
            ctx.strokeEllipse(in: faceRect)
            drawHeadConstruction(in: ctx, faceRect: faceRect)
        }
    }

    private static func drawHeadConstruction(in ctx: CGContext, faceRect: CGRect) {
        let centerLine = UIBezierPath()
        centerLine.move(to: CGPoint(x: faceRect.midX, y: faceRect.minY + faceRect.height * 0.14))
        centerLine.addQuadCurve(
            to: CGPoint(x: faceRect.midX, y: faceRect.maxY - faceRect.height * 0.12),
            controlPoint: CGPoint(x: faceRect.midX + faceRect.width * 0.03, y: faceRect.midY)
        )
        drawConstructionPath(centerLine, in: ctx, alpha: 0.28, lineWidth: 1.96)

        let eyeBand = UIBezierPath()
        eyeBand.move(to: CGPoint(x: faceRect.minX + faceRect.width * 0.17, y: faceRect.minY + faceRect.height * 0.42))
        eyeBand.addQuadCurve(
            to: CGPoint(x: faceRect.maxX - faceRect.width * 0.17, y: faceRect.minY + faceRect.height * 0.42),
            controlPoint: CGPoint(x: faceRect.midX, y: faceRect.minY + faceRect.height * 0.38)
        )
        drawConstructionPath(eyeBand, in: ctx, alpha: 0.24, lineWidth: 1.8)

        let jawBand = UIBezierPath()
        jawBand.move(to: CGPoint(x: faceRect.minX + faceRect.width * 0.24, y: faceRect.minY + faceRect.height * 0.72))
        jawBand.addQuadCurve(
            to: CGPoint(x: faceRect.maxX - faceRect.width * 0.24, y: faceRect.minY + faceRect.height * 0.72),
            controlPoint: CGPoint(x: faceRect.midX, y: faceRect.minY + faceRect.height * 0.77)
        )
        drawConstructionPath(jawBand, in: ctx, alpha: 0.22, lineWidth: 1.72)
    }

    private static func drawFlowGuides(
        faceObs: VNFaceObservation?,
        bodyObs: VNHumanBodyPoseObservation?,
        in ctx: CGContext,
        size: CGSize
    ) {
        guard let bodyObs, let allJoints = try? bodyObs.recognizedPoints(.all) else { return }

        let threshold: Float = 0.3
        func pt(_ joint: VNHumanBodyPoseObservation.JointName) -> CGPoint? {
            guard let p = allJoints[joint], p.confidence >= threshold else { return nil }
            return CGPoint(x: p.location.x * size.width,
                           y: (1 - p.location.y) * size.height)
        }

        guard let ls = pt(.leftShoulder),
              let rs = pt(.rightShoulder),
              let lh = pt(.leftHip),
              let rh = pt(.rightHip) else { return }

        let torso = makeTorsoShell(ls: ls, rs: rs, lh: lh, rh: rh)
        let shoulderCenter = torso.shoulderCenter
        let waistCenter = midpoint(torso.waistLeft, torso.waistRight)
        let hipCenter = torso.hipCenter

        let faceRect: CGRect? = faceObs.map { face in
            let bb = face.boundingBox
            return CGRect(
                x: bb.origin.x * size.width,
                y: (1 - bb.origin.y - bb.height) * size.height,
                width: bb.width * size.width,
                height: bb.height * size.height
            )
        }

        let nose = pt(.nose)
        let neck = pt(.neck)
        let headEntry  = makeHeadFlowStart(faceRect: faceRect, nose: nose, neck: neck)
        let headCenter = makeHeadFlowCenter(faceRect: faceRect, nose: nose, neck: neck)
        let leadLeg = preferredFlowLeg(
            hipCenter: hipCenter,
            lateralAxis: torso.shoulderAxis,
            leftKnee: pt(.leftKnee),
            leftAnkle: pt(.leftAnkle),
            rightKnee: pt(.rightKnee),
            rightAnkle: pt(.rightAnkle)
        )

        guard let headEntry, let headCenter, let leadLeg else { return }

        let footTail = leadLeg.ankle + normalized(leadLeg.ankle - leadLeg.knee) * (distance(leadLeg.knee, leadLeg.ankle) * 0.26)
        let torsoBend = dot(hipCenter - shoulderCenter, torso.shoulderAxis)

        let flowPath = UIBezierPath()
        flowPath.move(to: headEntry)
        flowPath.addQuadCurve(
            to: headCenter,
            controlPoint: midpoint(headEntry, headCenter) - torso.torsoAxis * (torso.torsoHeight * 0.10)
        )
        flowPath.addCurve(
            to: waistCenter,
            controlPoint1: headCenter + torso.torsoAxis * (torso.torsoHeight * 0.16) + torso.shoulderAxis * (torsoBend * 0.12),
            controlPoint2: waistCenter - torso.torsoAxis * (torso.torsoHeight * 0.18) + torso.shoulderAxis * (torsoBend * 0.18)
        )
        flowPath.addCurve(
            to: leadLeg.knee,
            controlPoint1: waistCenter + torso.torsoAxis * (torso.torsoHeight * 0.14),
            controlPoint2: leadLeg.knee - normalized(leadLeg.knee - hipCenter) * (torso.torsoHeight * 0.12)
        )
        flowPath.addQuadCurve(
            to: footTail,
            controlPoint: leadLeg.ankle - normalized(leadLeg.knee - leadLeg.ankle) * (distance(leadLeg.knee, leadLeg.ankle) * 0.10)
        )
        drawConstructionPath(flowPath, in: ctx, alpha: 0.30, lineWidth: 1.8)

        let shoulderSweep = UIBezierPath()
        shoulderSweep.move(to: lerp(torso.topLeft, torso.ribLeft, 0.34))
        shoulderSweep.addQuadCurve(
            to: lerp(torso.topRight, torso.ribRight, 0.42),
            controlPoint: shoulderCenter + torso.torsoAxis * (torso.torsoHeight * 0.10) + torso.shoulderAxis * (torsoBend * 0.08)
        )
        drawConstructionPath(shoulderSweep, in: ctx, alpha: 0.24, lineWidth: 1.92)

        let abdominalSweep = UIBezierPath()
        abdominalSweep.move(to: torso.waistLeft + torso.shoulderAxis * (torso.shoulderSpan * 0.08))
        abdominalSweep.addQuadCurve(
            to: torso.waistRight - torso.shoulderAxis * (torso.shoulderSpan * 0.08),
            controlPoint: hipCenter - torso.torsoAxis * (torso.torsoHeight * 0.05)
        )
        drawConstructionPath(abdominalSweep, in: ctx, alpha: 0.22, lineWidth: 1.8)
    }

    private static func makeHeadFlowStart(faceRect: CGRect?, nose: CGPoint?, neck: CGPoint?) -> CGPoint? {
        if let faceRect {
            return CGPoint(x: faceRect.midX - faceRect.width * 0.08, y: faceRect.minY - faceRect.height * 0.26)
        }
        if let nose, let neck {
            let headAxis = normalized(neck - nose)
            return nose - headAxis * (distance(nose, neck) * 1.05)
        }
        return nose
    }

    private static func makeHeadFlowCenter(faceRect: CGRect?, nose: CGPoint?, neck: CGPoint?) -> CGPoint? {
        if let faceRect {
            return CGPoint(x: faceRect.midX, y: faceRect.minY + faceRect.height * 0.48)
        }
        if let nose, let neck {
            return midpoint(nose, neck)
        }
        return nose
    }

    private static func preferredFlowLeg(
        hipCenter: CGPoint,
        lateralAxis: CGPoint,
        leftKnee: CGPoint?, leftAnkle: CGPoint?,
        rightKnee: CGPoint?, rightAnkle: CGPoint?
    ) -> (knee: CGPoint, ankle: CGPoint)? {
        let candidates: [(knee: CGPoint, ankle: CGPoint)] = [
            (leftKnee, leftAnkle), (rightKnee, rightAnkle)
        ].compactMap { knee, ankle in
            guard let knee, let ankle else { return nil }
            return (knee, ankle)
        }
        guard !candidates.isEmpty else { return nil }
        return candidates.min { lhs, rhs in
            let lhsScore = abs(dot(lhs.ankle - hipCenter, lateralAxis)) + abs(dot(lhs.knee - hipCenter, lateralAxis)) * 0.4
            let rhsScore = abs(dot(rhs.ankle - hipCenter, lateralAxis)) + abs(dot(rhs.knee - hipCenter, lateralAxis)) * 0.4
            return lhsScore < rhsScore
        }
    }

    private static func drawObservedHandPalm(
        allPoints: [VNHumanHandPoseObservation.JointName: VNRecognizedPoint],
        size: CGSize,
        baseAlpha: CGFloat = 1.0,
        in ctx: CGContext
    ) {
        let threshold: Float = 0.3
        func pt(_ joint: VNHumanHandPoseObservation.JointName) -> CGPoint? {
            guard let p = allPoints[joint], p.confidence >= threshold else { return nil }
            return CGPoint(x: p.location.x * size.width, y: (1 - p.location.y) * size.height)
        }

        guard let wrist = pt(.wrist),
              let thumbCMC = pt(.thumbCMC), let thumbMP = pt(.thumbMP),
              let indexMCP = pt(.indexMCP), let middleMCP = pt(.middleMCP),
              let ringMCP = pt(.ringMCP),  let littleMCP = pt(.littleMCP) else { return }

        let knuckleCenter = average([indexMCP, middleMCP, ringMCP, littleMCP])
        let palmVector = knuckleCenter - wrist
        guard length(palmVector) > 0.0001 else { return }

        let palmDir = normalized(palmVector)
        let palmNormal = perpendicular(palmDir)
        let knuckleSpan = max(distance(indexMCP, littleMCP), 1)
        let wristOuter = wrist + palmNormal * (knuckleSpan * 0.18)
        let wristInner = wrist - palmNormal * (knuckleSpan * 0.16)
        let thumbBridge = midpoint(thumbCMC, thumbMP)

        let path = UIBezierPath()
        path.move(to: wristOuter)
        path.addQuadCurve(to: thumbCMC, controlPoint: wrist + palmNormal * (knuckleSpan * 0.18) + palmDir * (knuckleSpan * 0.20))
        path.addQuadCurve(to: indexMCP, controlPoint: thumbBridge + palmDir * (knuckleSpan * 0.10))
        path.addCurve(to: littleMCP,
                      controlPoint1: midpoint(indexMCP, middleMCP) + palmDir * (knuckleSpan * 0.12),
                      controlPoint2: midpoint(ringMCP, littleMCP) + palmDir * (knuckleSpan * 0.08))
        path.addQuadCurve(to: wristInner, controlPoint: wrist - palmNormal * (knuckleSpan * 0.14) + palmDir * (knuckleSpan * 0.34))
        path.addQuadCurve(to: wristOuter, controlPoint: wrist - palmDir * (knuckleSpan * 0.14))
        path.close()

        ctx.addPath(path.cgPath)
        ctx.setFillColor(UIColor.white.withAlphaComponent(baseAlpha).cgColor)
        ctx.setStrokeColor(UIColor.black.withAlphaComponent(0.64 * baseAlpha).cgColor)
        ctx.setLineWidth(1.0)
        ctx.drawPath(using: .fillStroke)
        ctx.setStrokeColor(UIColor.black.cgColor)

        let palmGuide = UIBezierPath()
        palmGuide.move(to: wrist)
        palmGuide.addQuadCurve(to: middleMCP, controlPoint: midpoint(wrist, middleMCP) + palmNormal * (knuckleSpan * 0.05))
        drawConstructionPath(palmGuide, in: ctx, alpha: 0.16 * baseAlpha, lineWidth: 0.72)

        let knuckleGuide = UIBezierPath()
        knuckleGuide.move(to: indexMCP)
        knuckleGuide.addCurve(to: littleMCP,
                               controlPoint1: midpoint(indexMCP, middleMCP) + palmDir * (knuckleSpan * 0.08),
                               controlPoint2: midpoint(ringMCP, littleMCP) + palmDir * (knuckleSpan * 0.06))
        drawConstructionPath(knuckleGuide, in: ctx, alpha: 0.14 * baseAlpha, lineWidth: 0.68)
    }

    private static func drawObservedFingerDetails(
        allPoints: [VNHumanHandPoseObservation.JointName: VNRecognizedPoint],
        size: CGSize,
        in ctx: CGContext
    ) {
        let threshold: Float = 0.3
        func pt(_ joint: VNHumanHandPoseObservation.JointName) -> CGPoint? {
            guard let p = allPoints[joint], p.confidence >= threshold else { return nil }
            return CGPoint(x: p.location.x * size.width, y: (1 - p.location.y) * size.height)
        }

        let tipPairs: [(VNHumanHandPoseObservation.JointName, VNHumanHandPoseObservation.JointName)] = [
            (.thumbIP, .thumbTip), (.indexDIP, .indexTip),
            (.middleDIP, .middleTip), (.ringDIP, .ringTip), (.littleDIP, .littleTip)
        ]

        for (previousJoint, tipJoint) in tipPairs {
            guard let previous = pt(previousJoint), let tip = pt(tipJoint) else { continue }
            drawFingerTipCap(tip: tip, previous: previous, scale: distance(previous, tip) * 0.34, alpha: 0.60, in: ctx)
        }
    }

    private static func drawFallbackHandPalm(
        wrist: CGPoint, thumbMcp: CGPoint,
        mcpFirst: CGPoint, mcpLast: CGPoint,
        direction: CGPoint, perp: CGPoint, handScale: CGFloat,
        baseAlpha: CGFloat = 1.0,
        in ctx: CGContext
    ) {
        let wristOuter = wrist + perp * (handScale * 0.22)
        let wristInner = wrist - perp * (handScale * 0.20)
        let palmArch   = midpoint(mcpFirst, mcpLast) + direction * (handScale * 0.14)

        let path = UIBezierPath()
        path.move(to: wristOuter)
        path.addQuadCurve(to: thumbMcp, controlPoint: wrist + perp * (handScale * 0.30) + direction * (handScale * 0.14))
        path.addQuadCurve(to: mcpFirst, controlPoint: midpoint(thumbMcp, mcpFirst) + direction * (handScale * 0.10))
        path.addQuadCurve(to: mcpLast, controlPoint: palmArch)
        path.addQuadCurve(to: wristInner, controlPoint: midpoint(mcpLast, wristInner) + direction * (handScale * 0.18) - perp * (handScale * 0.06))
        path.addQuadCurve(to: wristOuter, controlPoint: wrist - direction * (handScale * 0.12))
        path.close()

        ctx.addPath(path.cgPath)
        ctx.setFillColor(UIColor.white.withAlphaComponent(baseAlpha).cgColor)
        ctx.setStrokeColor(UIColor.black.withAlphaComponent(0.58 * baseAlpha).cgColor)
        ctx.setLineWidth(0.92)
        ctx.drawPath(using: .fillStroke)
        ctx.setStrokeColor(UIColor.black.cgColor)

        let palmGuide = UIBezierPath()
        palmGuide.move(to: wrist)
        palmGuide.addQuadCurve(to: midpoint(mcpFirst, mcpLast), controlPoint: wrist + direction * (handScale * 0.18))
        drawConstructionPath(palmGuide, in: ctx, alpha: 0.14 * baseAlpha, lineWidth: 0.68)
    }

    private static func drawFingerTipCap(
        tip: CGPoint, previous: CGPoint,
        scale: CGFloat, alpha: CGFloat,
        in ctx: CGContext
    ) {
        let axis = normalized(tip - previous)
        drawJointEllipse(center: tip, axis: axis,
                         majorRadius: max(scale * 0.92, 1.2), minorRadius: max(scale * 0.56, 0.8),
                         fillWhite: true, strokeAlpha: alpha, lineWidth: 0.72, in: ctx)
    }

    private static func drawFaceLandmarkRegion(
        _ region: VNFaceLandmarkRegion2D?, in ctx: CGContext,
        faceRect: CGRect, closed: Bool, lineWidth: CGFloat, alpha: CGFloat
    ) {
        guard let region, region.pointCount > 1 else { return }
        let pts = region.normalizedPoints.map { point in
            CGPoint(x: faceRect.origin.x + point.x * faceRect.width,
                    y: faceRect.origin.y + (1 - point.y) * faceRect.height)
        }

        ctx.setLineWidth(lineWidth)
        ctx.setStrokeColor(UIColor.black.withAlphaComponent(alpha).cgColor)
        ctx.move(to: pts[0])
        for pt in pts.dropFirst() { ctx.addLine(to: pt) }
        if closed { ctx.closePath() }
        ctx.strokePath()
        ctx.setStrokeColor(UIColor.black.cgColor)
    }

    private static func drawConstructionPath(
        _ path: UIBezierPath, in ctx: CGContext,
        alpha: CGFloat, lineWidth: CGFloat
    ) {
        ctx.addPath(path.cgPath)
        ctx.setStrokeColor(UIColor.black.withAlphaComponent(alpha).cgColor)
        ctx.setLineWidth(lineWidth)
        ctx.strokePath()
        ctx.setStrokeColor(UIColor.black.cgColor)
    }

    private static func drawJointEllipse(
        center: CGPoint, axis: CGPoint,
        majorRadius: CGFloat, minorRadius: CGFloat,
        fillWhite: Bool, strokeAlpha: CGFloat, lineWidth: CGFloat,
        in ctx: CGContext
    ) {
        guard majorRadius > 0, minorRadius > 0 else { return }
        let resolvedAxis = length(axis) > 0.0001 ? axis : CGPoint(x: 1, y: 0)
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.rotate(by: atan2(resolvedAxis.y, resolvedAxis.x))

        let rect = CGRect(x: -majorRadius, y: -minorRadius, width: majorRadius * 2, height: minorRadius * 2)
        if fillWhite {
            ctx.setFillColor(UIColor.white.cgColor)
            ctx.fillEllipse(in: rect)
        }
        ctx.setStrokeColor(UIColor.black.withAlphaComponent(strokeAlpha).cgColor)
        ctx.setLineWidth(lineWidth)
        ctx.strokeEllipse(in: rect)
        ctx.restoreGState()
        ctx.setStrokeColor(UIColor.black.cgColor)
    }
}

// MARK: - Geometry Helpers
private func midpoint(_ a: CGPoint, _ b: CGPoint) -> CGPoint {
    CGPoint(x: (a.x + b.x) * 0.5, y: (a.y + b.y) * 0.5)
}

private func average(_ points: [CGPoint]) -> CGPoint {
    guard !points.isEmpty else { return .zero }
    let sum = points.reduce(.zero) { partial, point in partial + point }
    return sum / CGFloat(points.count)
}

private func lerp(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
    a + (b - a) * t
}

private func length(_ v: CGPoint) -> CGFloat {
    sqrt(v.x * v.x + v.y * v.y)
}

private func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
    length(b - a)
}

private func dot(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
    (a.x * b.x) + (a.y * b.y)
}

private func normalized(_ v: CGPoint) -> CGPoint {
    let len = length(v)
    guard len > 0.0001 else { return .zero }
    return v / len
}

private func perpendicular(_ v: CGPoint) -> CGPoint {
    CGPoint(x: -v.y, y: v.x)
}

private extension CGPoint {
    static func + (lhs: CGPoint, rhs: CGPoint) -> CGPoint { CGPoint(x: lhs.x + rhs.x, y: lhs.y + rhs.y) }
    static func - (lhs: CGPoint, rhs: CGPoint) -> CGPoint { CGPoint(x: lhs.x - rhs.x, y: lhs.y - rhs.y) }
    static prefix func - (value: CGPoint) -> CGPoint { CGPoint(x: -value.x, y: -value.y) }
    static func * (lhs: CGPoint, rhs: CGFloat) -> CGPoint { CGPoint(x: lhs.x * rhs, y: lhs.y * rhs) }
    static func / (lhs: CGPoint, rhs: CGFloat) -> CGPoint { CGPoint(x: lhs.x / rhs, y: lhs.y / rhs) }
}

