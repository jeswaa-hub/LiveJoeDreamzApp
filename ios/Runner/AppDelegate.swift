import AVFoundation
import CoreGraphics
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var videoCollageEncoder: JournalVideoCollageEncoder?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let messenger = engineBridge.applicationRegistrar.messenger()
    let channel = FlutterMethodChannel(
      name: "com.livejoedreamz.dreamcommunity/video_collage",
      binaryMessenger: messenger
    )
    let encoder = JournalVideoCollageEncoder(channel: channel)
    self.videoCollageEncoder = encoder

    channel.setMethodCallHandler { [weak encoder] call, result in
      switch call.method {
      case "renderCollage":
        let args = (call.arguments as? [String: Any]) ?? [:]
        encoder?.render(args: args, result: result)
      case "cancelRender":
        encoder?.cancel()
        result(true)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}

/// Hardware-accelerated on-device H.264 MP4 Video Collage Encoder for iOS (AVAssetWriter).
/// Style A: Instagram Reels / CapCut Highlight Dump (Intro + 1-by-1 Smart Portrait/Landscape Slides + Outro).
private final class JournalVideoCollageEncoder {
  private let channel: FlutterMethodChannel
  private let queue = DispatchQueue(label: "com.livejoedreamz.video_collage", qos: .userInitiated)
  private var isCancelled = false

  init(channel: FlutterMethodChannel) {
    self.channel = channel
  }

  func cancel() {
    isCancelled = true
  }

  func render(args: [String: Any], result: @escaping FlutterResult) {
    isCancelled = false
    guard let outputPath = args["outputPath"] as? String, !outputPath.isEmpty else {
      result(FlutterError(code: "INVALID_ARGS", message: "Missing outputPath", details: nil))
      return
    }
    let width = ((args["width"] as? NSNumber)?.intValue ?? 720) & ~15
    let height = ((args["height"] as? NSNumber)?.intValue ?? 1280) & ~15
    let fps = (args["fps"] as? NSNumber)?.intValue ?? 24
    let bitrate = (args["bitrate"] as? NSNumber)?.intValue ?? 3_500_000
    let dateLabel = (args["dateLabel"] as? String) ?? ""
    let scenes = (args["scenes"] as? [[String: Any]]) ?? []

    if scenes.isEmpty {
      result(FlutterError(code: "NO_SCENES", message: "No journal content to export", details: nil))
      return
    }

    queue.async { [weak self] in
      guard let self = self else { return }
      do {
        try self.encodeToMp4(
          outputPath: outputPath,
          width: width,
          height: height,
          fps: fps,
          bitrate: bitrate,
          dateLabel: dateLabel,
          scenes: scenes
        )
        if self.isCancelled {
          try? FileManager.default.removeItem(atPath: outputPath)
          DispatchQueue.main.async {
            result(FlutterError(code: "CANCELLED", message: "Export cancelled", details: nil))
          }
        } else {
          DispatchQueue.main.async { result(outputPath) }
        }
      } catch {
        try? FileManager.default.removeItem(atPath: outputPath)
        DispatchQueue.main.async {
          result(FlutterError(code: "ENCODE_ERROR", message: error.localizedDescription, details: nil))
        }
      }
    }
  }

  private func postProgress(_ progress: Double, stage: String) {
    DispatchQueue.main.async { [weak self] in
      self?.channel.invokeMethod("onProgress", arguments: [
        "progress": min(1.0, max(0.0, progress)),
        "stage": stage
      ])
    }
  }

  private func encodeToMp4(
    outputPath: String,
    width: Int,
    height: Int,
    fps: Int,
    bitrate: Int,
    dateLabel: String,
    scenes: [[String: Any]]
  ) throws {
    let outUrl = URL(fileURLWithPath: outputPath)
    try? FileManager.default.removeItem(at: outUrl)

    let writer = try AVAssetWriter(outputURL: outUrl, fileType: .mp4)
    let videoSettings: [String: Any] = [
      AVVideoCodecKey: AVVideoCodecType.h264,
      AVVideoWidthKey: width,
      AVVideoHeightKey: height,
      AVVideoCompressionPropertiesKey: [
        AVVideoAverageBitRateKey: bitrate,
        AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel
      ]
    ]
    let writerInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
    writerInput.expectsMediaDataInRealTime = false

    let sourceAttrs: [String: Any] = [
      kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
      kCVPixelBufferWidthKey as String: width,
      kCVPixelBufferHeightKey as String: height
    ]
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(
      assetWriterInput: writerInput,
      sourcePixelBufferAttributes: sourceAttrs
    )
    writer.add(writerInput)
    writer.startWriting()
    writer.startSession(atSourceTime: .zero)

    struct SlideItem {
      let letter: String
      let title: String
      let accentHex: UInt32
      let caption: String
      let imagePath: String?
      let videoPath: String?
    }

    var slides: [SlideItem] = []
    for scene in scenes {
      let letter = (scene["letter"] as? String) ?? "D"
      let title = (scene["title"] as? String) ?? "DREAM"
      let accentHex = (scene["accentColor"] as? NSNumber)?.uint32Value ?? 0xFF00DBE9
      let caption = (scene["caption"] as? String) ?? ""
      let imagePaths = ((scene["imagePaths"] as? [String]) ?? []).filter { FileManager.default.fileExists(atPath: $0) }.prefix(4)
      let videoPaths = ((scene["videoPaths"] as? [String]) ?? []).filter { FileManager.default.fileExists(atPath: $0) }.prefix(3)
      if imagePaths.isEmpty && videoPaths.isEmpty {
        slides.append(SlideItem(letter: letter, title: title, accentHex: accentHex, caption: caption, imagePath: nil, videoPath: nil))
      } else {
        for p in imagePaths {
          slides.append(SlideItem(letter: letter, title: title, accentHex: accentHex, caption: caption, imagePath: p, videoPath: nil))
        }
        for v in videoPaths {
          slides.append(SlideItem(letter: letter, title: title, accentHex: accentHex, caption: caption, imagePath: nil, videoPath: v))
        }
      }
    }

    var frameIndex: Int64 = 0
    let totalSteps = Double(max(1, slides.count) + 2)

    // 1. Intro Card (1.5s)
    postProgress(0.02, stage: "Rendering Intro...")
    let introFrames = max(1, Int(1.5 * Double(fps)))
    for f in 0..<introFrames {
      if isCancelled { break }
      let t = introFrames > 1 ? CGFloat(f) / CGFloat(introFrames - 1) : 1.0
      appendCustomFrame(adaptor: adaptor, input: writerInput, frameIndex: frameIndex, fps: fps, width: width, height: height) { bounds in
        self.drawIntroFrame(in: bounds, dateLabel: dateLabel, localProgress: t)
      }
      frameIndex += 1
    }

    // 2. 1-by-1 Media Slides
    let totalSlides = max(1, slides.count)
    for (slideIdx, slide) in slides.enumerated() {
      if isCancelled { break }
      let stage = "Rendering \(slide.title) (\(slideIdx + 1)/\(totalSlides))..."
      postProgress(Double(slideIdx + 1) / totalSteps, stage: stage)

      if let vPath = slide.videoPath {
        let asset = AVURLAsset(url: URL(fileURLWithPath: vPath))
        let durSec = min(4.5, max(1.5, CMTimeGetSeconds(asset.duration)))
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: CGFloat(width), height: CGFloat(height))
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero

        let clipFrames = max(1, Int(durSec * Double(fps)))
        var lastFrame: UIImage?
        for f in 0..<clipFrames {
          if isCancelled { break }
          let tSec = Double(f) / Double(fps)
          let cmTime = CMTime(seconds: tSec, preferredTimescale: 600)
          if let cgImg = try? generator.copyCGImage(at: cmTime, actualTime: nil) {
            lastFrame = UIImage(cgImage: cgImg)
          }
          let localT = clipFrames > 1 ? CGFloat(f) / CGFloat(clipFrames - 1) : 1.0
          appendCustomFrame(adaptor: adaptor, input: writerInput, frameIndex: frameIndex, fps: fps, width: width, height: height) { bounds in
            self.drawSlideFrame(
              in: bounds,
              dateLabel: dateLabel,
              letter: slide.letter,
              title: slide.title,
              accentColor: self.uiColor(from: slide.accentHex),
              caption: slide.caption,
              sceneIndex: slideIdx,
              totalScenes: totalSlides,
              localProgress: localT,
              mediaImage: lastFrame,
              isVideo: true
            )
          }
          frameIndex += 1
        }
      } else {
        let img = slide.imagePath.flatMap { UIImage(contentsOfFile: $0) }
        let durSec = img != nil ? 2.2 : 2.4
        let slideFrames = max(1, Int(durSec * Double(fps)))
        for f in 0..<slideFrames {
          if isCancelled { break }
          let localT = slideFrames > 1 ? CGFloat(f) / CGFloat(slideFrames - 1) : 1.0
          appendCustomFrame(adaptor: adaptor, input: writerInput, frameIndex: frameIndex, fps: fps, width: width, height: height) { bounds in
            self.drawSlideFrame(
              in: bounds,
              dateLabel: dateLabel,
              letter: slide.letter,
              title: slide.title,
              accentColor: self.uiColor(from: slide.accentHex),
              caption: slide.caption,
              sceneIndex: slideIdx,
              totalScenes: totalSlides,
              localProgress: localT,
              mediaImage: img,
              isVideo: false
            )
          }
          frameIndex += 1
        }
      }
    }

    // 3. Outro Card (1.2s)
    if !isCancelled {
      postProgress(Double(slides.count + 1) / totalSteps, stage: "Rendering Outro...")
      let outroFrames = max(1, Int(1.2 * Double(fps)))
      for f in 0..<outroFrames {
        if isCancelled { break }
        let t = outroFrames > 1 ? CGFloat(f) / CGFloat(outroFrames - 1) : 1.0
        appendCustomFrame(adaptor: adaptor, input: writerInput, frameIndex: frameIndex, fps: fps, width: width, height: height) { bounds in
          self.drawOutroFrame(in: bounds, localProgress: t)
        }
        frameIndex += 1
      }
      postProgress(1.0, stage: "Finalizing MP4...")
    }

    writerInput.markAsFinished()
    let sem = DispatchSemaphore(value: 0)
    writer.finishWriting { sem.signal() }
    sem.wait()
  }

  private func appendCustomFrame(
    adaptor: AVAssetWriterInputPixelBufferAdaptor,
    input: AVAssetWriterInput,
    frameIndex: Int64,
    fps: Int,
    width: Int,
    height: Int,
    draw: (CGRect) -> Void
  ) {
    while !input.isReadyForMoreMediaData && !isCancelled {
      Thread.sleep(forTimeInterval: 0.005)
    }
    guard !isCancelled, let pool = adaptor.pixelBufferPool else { return }
    var pb: CVPixelBuffer?
    CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &pb)
    guard let pixelBuffer = pb else { return }

    CVPixelBufferLockBaseAddress(pixelBuffer, [])
    if let base = CVPixelBufferGetBaseAddress(pixelBuffer) {
      let cs = CGColorSpaceCreateDeviceRGB()
      let bpr = CVPixelBufferGetBytesPerRow(pixelBuffer)
      if let ctx = CGContext(
        data: base,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: bpr,
        space: cs,
        bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
      ) {
        UIGraphicsPushContext(ctx)
        ctx.translateBy(x: 0, y: CGFloat(height))
        ctx.scaleBy(x: 1, y: -1)
        draw(CGRect(x: 0, y: 0, width: width, height: height))
        UIGraphicsPopContext()
      }
    }
    CVPixelBufferUnlockBaseAddress(pixelBuffer, [])

    let pts = CMTime(value: frameIndex, timescale: CMTimeScale(fps))
    adaptor.append(pixelBuffer, withPresentationTime: pts)
  }

  private func easeOutCubic(_ t: CGFloat) -> CGFloat {
    let c = min(1.0, max(0.0, t))
    return 1.0 - pow(1.0 - c, 3.0)
  }

  private func drawSpaceBackground(in bounds: CGRect, accentColor: UIColor, localProgress: CGFloat) {
    guard let ctx = UIGraphicsGetCurrentContext() else { return }
    let w = bounds.width
    let h = bounds.height
    let scale = w / 720.0
    let cs = CGColorSpaceCreateDeviceRGB()

    let bgColors = [
      UIColor(red: 5/255, green: 18/255, blue: 34/255, alpha: 1).cgColor,
      UIColor(red: 8/255, green: 26/255, blue: 48/255, alpha: 1).cgColor,
      UIColor(red: 4/255, green: 14/255, blue: 26/255, alpha: 1).cgColor
    ] as CFArray
    if let grad = CGGradient(colorsSpace: cs, colors: bgColors, locations: [0.0, 0.5, 1.0]) {
      ctx.drawLinearGradient(grad, start: .zero, end: CGPoint(x: w, y: h), options: [])
    }

    let driftX = sin(localProgress * .pi) * 32.0 * scale
    let driftY = cos(localProgress * .pi) * 24.0 * scale
    if let topOrb = CGGradient(
      colorsSpace: cs,
      colors: [accentColor.withAlphaComponent(0.24).cgColor, UIColor.clear.cgColor] as CFArray,
      locations: [0.0, 1.0]
    ) {
      let c = CGPoint(x: w * 0.25 + driftX, y: h * 0.24 + driftY)
      ctx.drawRadialGradient(topOrb, startCenter: c, startRadius: 0, endCenter: c, endRadius: w * 0.72, options: [])
    }
    if let botOrb = CGGradient(
      colorsSpace: cs,
      colors: [UIColor(red: 1.0, green: 171/255, blue: 240/255, alpha: 0.16).cgColor, UIColor.clear.cgColor] as CFArray,
      locations: [0.0, 1.0]
    ) {
      let c = CGPoint(x: w * 0.78 - driftX, y: h * 0.76 - driftY)
      ctx.drawRadialGradient(botOrb, startCenter: c, startRadius: 0, endCenter: c, endRadius: w * 0.65, options: [])
    }
  }

  private func drawIntroFrame(in bounds: CGRect, dateLabel: String, localProgress: CGFloat) {
    let w = bounds.width
    let h = bounds.height
    let scale = w / 720.0
    let cyan = UIColor(red: 0, green: 219/255, blue: 233/255, alpha: 1)

    drawSpaceBackground(in: bounds, accentColor: cyan, localProgress: localProgress)

    let enterT = easeOutCubic(localProgress / 0.35)
    let exitT: CGFloat = localProgress > 0.80 ? easeOutCubic((1.0 - localProgress) / 0.20) : 1.0
    let alpha = min(1.0, max(0.0, enterT * exitT))
    let liftY = (1.0 - enterT) * 28.0 * scale

    let centerPara = NSMutableParagraphStyle()
    centerPara.alignment = .center

    let eyebrow = "D.R.E.A.M JOURNAL" as NSString
    eyebrow.draw(
      in: CGRect(x: 0, y: h * 0.40 + liftY, width: w, height: 30 * scale),
      withAttributes: [
        .font: UIFont.monospacedSystemFont(ofSize: 16 * scale, weight: .bold),
        .foregroundColor: cyan.withAlphaComponent(alpha),
        .kern: 4.0 * scale,
        .paragraphStyle: centerPara
      ]
    )

    let title = "MY D.R.E.A.M DAY" as NSString
    title.draw(
      in: CGRect(x: 24 * scale, y: h * 0.445 + liftY, width: w - 48 * scale, height: 70 * scale),
      withAttributes: [
        .font: UIFont.systemFont(ofSize: 48 * scale, weight: .black),
        .foregroundColor: UIColor.white.withAlphaComponent(alpha),
        .kern: 1.5 * scale,
        .paragraphStyle: centerPara
      ]
    )

    let lineW = 110.0 * scale * enterT
    cyan.withAlphaComponent(alpha).setFill()
    UIBezierPath(
      roundedRect: CGRect(x: (w - lineW) / 2, y: h * 0.525 + liftY, width: lineW, height: 4 * scale),
      cornerRadius: 2 * scale
    ).fill()

    if !dateLabel.isEmpty {
      (dateLabel.uppercased() as NSString).draw(
        in: CGRect(x: 0, y: h * 0.55 + liftY, width: w, height: 32 * scale),
        withAttributes: [
          .font: UIFont.monospacedSystemFont(ofSize: 18 * scale, weight: .semibold),
          .foregroundColor: UIColor(red: 210/255, green: 228/255, blue: 244/255, alpha: 0.9 * alpha),
          .kern: 2.0 * scale,
          .paragraphStyle: centerPara
        ]
      )
    }
  }

  private func drawOutroFrame(in bounds: CGRect, localProgress: CGFloat) {
    let w = bounds.width
    let h = bounds.height
    let scale = w / 720.0
    let cyan = UIColor(red: 0, green: 219/255, blue: 233/255, alpha: 1)

    drawSpaceBackground(in: bounds, accentColor: cyan, localProgress: localProgress)

    let enterT = easeOutCubic(localProgress / 0.35)
    let exitT: CGFloat = localProgress > 0.78 ? easeOutCubic((1.0 - localProgress) / 0.22) : 1.0
    let alpha = min(1.0, max(0.0, enterT * exitT))
    let liftY = (1.0 - enterT) * 20.0 * scale

    let centerPara = NSMutableParagraphStyle()
    centerPara.alignment = .center

    ("D.R.E.A.M JOURNAL" as NSString).draw(
      in: CGRect(x: 24 * scale, y: h * 0.44 + liftY, width: w - 48 * scale, height: 56 * scale),
      withAttributes: [
        .font: UIFont.systemFont(ofSize: 38 * scale, weight: .black),
        .foregroundColor: UIColor.white.withAlphaComponent(alpha),
        .kern: 2.5 * scale,
        .paragraphStyle: centerPara
      ]
    )

    let lineW = 84.0 * scale * enterT
    cyan.withAlphaComponent(alpha).setFill()
    UIBezierPath(
      roundedRect: CGRect(x: (w - lineW) / 2, y: h * 0.505 + liftY, width: lineW, height: 3.5 * scale),
      cornerRadius: 2 * scale
    ).fill()

    ("LIVEJOEDREAMZ" as NSString).draw(
      in: CGRect(x: 0, y: h * 0.525 + liftY, width: w, height: 30 * scale),
      withAttributes: [
        .font: UIFont.monospacedSystemFont(ofSize: 16 * scale, weight: .bold),
        .foregroundColor: cyan.withAlphaComponent(0.95 * alpha),
        .kern: 4.5 * scale,
        .paragraphStyle: centerPara
      ]
    )
  }

  private func drawSlideFrame(
    in bounds: CGRect,
    dateLabel: String,
    letter: String,
    title: String,
    accentColor: UIColor,
    caption: String,
    sceneIndex: Int,
    totalScenes: Int,
    localProgress: CGFloat,
    mediaImage: UIImage?,
    isVideo: Bool
  ) {
    guard let ctx = UIGraphicsGetCurrentContext() else { return }
    let w = bounds.width
    let h = bounds.height
    let scale = w / 720.0
    let padX = 28.0 * scale
    let cs = CGColorSpaceCreateDeviceRGB()

    let enterT = easeOutCubic(localProgress / 0.14)
    let exitT: CGFloat = localProgress > 0.90 ? easeOutCubic((1.0 - localProgress) / 0.10) : 1.0
    let sceneAlpha = min(1.0, max(0.0, enterT * exitT))

    // 1. Smart Orientation Media Stage (Portrait = Full-Screen 9:16; Landscape = Stay As Is Fit-Contain Card)
    if let img = mediaImage, img.size.width > 0 && img.size.height > 0 {
      let isPortrait = img.size.height >= img.size.width
      if isPortrait {
        let zoom: CGFloat = isVideo ? 1.0 : (1.0 + 0.025 * localProgress)
        drawAspectFill(image: img, in: bounds, zoom: zoom)
      } else {
        // Darkened ambient backdrop so landscape stays completely uncropped
        drawSpaceBackground(in: bounds, accentColor: accentColor, localProgress: localProgress)
        ctx.saveGState()
        ctx.setAlpha(0.22)
        drawAspectFill(image: img, in: bounds, zoom: 1.15)
        ctx.restoreGState()
        UIColor(red: 5/255, green: 14/255, blue: 26/255, alpha: 0.62).setFill()
        UIRectFill(bounds)

        // Centered landscape cinema card (fit-contain, zero crop/zoom)
        let cardW = w - padX * 2
        let cardH = cardW * (img.size.height / img.size.width)
        let maxCardH = h * 0.56
        let finalH = min(cardH, maxCardH)
        let finalW = finalH * (img.size.width / img.size.height)
        let cardRect = CGRect(
          x: (w - finalW) / 2,
          y: (h - finalH) / 2 - 20 * scale,
          width: finalW,
          height: finalH
        )
        let cardPath = UIBezierPath(roundedRect: cardRect, cornerRadius: 20 * scale)
        ctx.saveGState()
        cardPath.addClip()
        img.draw(in: cardRect)
        ctx.restoreGState()

        UIColor.white.withAlphaComponent(0.28).setStroke()
        cardPath.lineWidth = 2.0 * scale
        cardPath.stroke()
      }
    } else {
      // Text-only reflection card
      drawSpaceBackground(in: bounds, accentColor: accentColor, localProgress: localProgress)
      let quote = caption.isEmpty ? title : caption
      let qPara = NSMutableParagraphStyle()
      qPara.alignment = .center
      qPara.lineSpacing = 6 * scale
      (quote as NSString).draw(
        in: CGRect(x: padX + 18 * scale, y: h * 0.36, width: w - (padX + 18 * scale) * 2, height: h * 0.32),
        withAttributes: [
          .font: UIFont.systemFont(ofSize: 32 * scale, weight: .bold),
          .foregroundColor: UIColor.white,
          .paragraphStyle: qPara
        ]
      )
    }

    // 2. Top & Bottom Reels Scrim Gradients for crisp legibility
    if let topScrim = CGGradient(
      colorsSpace: cs,
      colors: [UIColor.black.withAlphaComponent(0.62).cgColor, UIColor.clear.cgColor] as CFArray,
      locations: [0.0, 1.0]
    ) {
      ctx.drawLinearGradient(topScrim, start: .zero, end: CGPoint(x: 0, y: h * 0.18), options: [])
    }
    if let botScrim = CGGradient(
      colorsSpace: cs,
      colors: [UIColor.clear.cgColor, UIColor.black.withAlphaComponent(0.84).cgColor] as CFArray,
      locations: [0.0, 1.0]
    ) {
      ctx.drawLinearGradient(botScrim, start: CGPoint(x: 0, y: h * 0.66), end: CGPoint(x: 0, y: h), options: [])
    }

    // 3. Top Story Progress Bar
    let barTop = 38.0 * scale
    let barGap = 6.0 * scale
    let barH = 4.5 * scale
    let segW = (w - padX * 2 - barGap * CGFloat(max(0, totalScenes - 1))) / CGFloat(max(1, totalScenes))
    for i in 0..<totalScenes {
      let left = padX + CGFloat(i) * (segW + barGap)
      UIColor.white.withAlphaComponent(0.24).setFill()
      UIBezierPath(roundedRect: CGRect(x: left, y: barTop, width: segW, height: barH), cornerRadius: barH).fill()
      let prog: CGFloat = i < sceneIndex ? 1.0 : (i == sceneIndex ? max(0.05, localProgress) : 0.0)
      if prog > 0 {
        UIColor.white.setFill()
        UIBezierPath(roundedRect: CGRect(x: left, y: barTop, width: segW * prog, height: barH), cornerRadius: barH).fill()
      }
    }

    // Top subtle brand + date
    let headerY = barTop + 18.0 * scale
    ("D.R.E.A.M JOURNAL" as NSString).draw(
      at: CGPoint(x: padX, y: headerY),
      withAttributes: [
        .font: UIFont.systemFont(ofSize: 16 * scale, weight: .heavy),
        .foregroundColor: UIColor.white.withAlphaComponent(0.92),
        .kern: 1.8 * scale
      ]
    )
    if !dateLabel.isEmpty {
      let dateStr = dateLabel.uppercased() as NSString
      let dateAttr: [NSAttributedString.Key: Any] = [
        .font: UIFont.monospacedSystemFont(ofSize: 13.5 * scale, weight: .bold),
        .foregroundColor: UIColor.white.withAlphaComponent(0.82)
      ]
      let dateSize = dateStr.size(withAttributes: dateAttr)
      dateStr.draw(at: CGPoint(x: w - padX - dateSize.width, y: headerY + 1 * scale), withAttributes: dateAttr)
    }

    // 4. Bottom Reels Overlay: Glowing Pillar Tag Pill + Clean 2-Line Caption
    let capEnter = easeOutCubic((localProgress - 0.04) / 0.18)
    let liftOffset = (1.0 - capEnter) * 18.0 * scale
    let hasCaption = mediaImage != nil && !caption.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    let pillY = (hasCaption ? h - 178 * scale : h - 110 * scale) + liftOffset

    let pillLabel = "\(letter.uppercased())  ·  \(title.uppercased())" as NSString
    let pillAttr: [NSAttributedString.Key: Any] = [
      .font: UIFont.systemFont(ofSize: 15 * scale, weight: .heavy),
      .foregroundColor: UIColor.white,
      .kern: 1.4 * scale
    ]
    let pillTextSize = pillLabel.size(withAttributes: pillAttr)
    let pillRect = CGRect(
      x: padX,
      y: pillY,
      width: pillTextSize.width + 42 * scale,
      height: 34 * scale
    )
    let pillPath = UIBezierPath(roundedRect: pillRect, cornerRadius: 17 * scale)
    UIColor(red: 5/255, green: 20/255, blue: 36/255, alpha: 0.78).setFill()
    pillPath.fill()
    accentColor.withAlphaComponent(0.85).setStroke()
    pillPath.lineWidth = 1.6 * scale
    pillPath.stroke()

    accentColor.setFill()
    UIBezierPath(
      ovalIn: CGRect(x: pillRect.minX + 14 * scale, y: pillRect.midY - 4.5 * scale, width: 9 * scale, height: 9 * scale)
    ).fill()
    pillLabel.draw(at: CGPoint(x: pillRect.minX + 30 * scale, y: pillRect.minY + 7.5 * scale), withAttributes: pillAttr)

    if hasCaption {
      let capPara = NSMutableParagraphStyle()
      capPara.lineBreakMode = .byTruncatingTail
      capPara.lineSpacing = 4 * scale
      let shadow = NSShadow()
      shadow.shadowColor = UIColor.black.withAlphaComponent(0.75)
      shadow.shadowBlurRadius = 6 * scale
      shadow.shadowOffset = CGSize(width: 0, height: 2 * scale)
      (caption as NSString).draw(
        in: CGRect(x: padX, y: pillRect.maxY + 14 * scale, width: w - padX * 2, height: 76 * scale),
        withAttributes: [
          .font: UIFont.systemFont(ofSize: 23 * scale, weight: .semibold),
          .foregroundColor: UIColor.white,
          .paragraphStyle: capPara,
          .shadow: shadow
        ]
      )
    }

    // Quiet footer watermark
    ("LIVEJOEDREAMZ" as NSString).draw(
      at: CGPoint(x: padX, y: h - 42 * scale),
      withAttributes: [
        .font: UIFont.monospacedSystemFont(ofSize: 12.5 * scale, weight: .bold),
        .foregroundColor: UIColor.white.withAlphaComponent(0.55),
        .kern: 2.2 * scale
      ]
    )

    if sceneAlpha < 0.995 {
      UIColor(red: 4/255, green: 14/255, blue: 26/255, alpha: (1.0 - sceneAlpha) * 0.75).setFill()
      UIRectFill(bounds)
    }
  }

  private func drawAspectFill(image: UIImage, in rect: CGRect, zoom: CGFloat = 1.0) {
    let imgSize = image.size
    guard imgSize.width > 0 && imgSize.height > 0 else { return }
    let scale = max(rect.width / imgSize.width, rect.height / imgSize.height) * zoom
    let drawW = imgSize.width * scale
    let drawH = imgSize.height * scale
    let drawRect = CGRect(
      x: rect.midX - drawW / 2,
      y: rect.midY - drawH / 2,
      width: drawW,
      height: drawH
    )
    image.draw(in: drawRect)
  }

  private func uiColor(from argb: UInt32) -> UIColor {
    let r = CGFloat((argb >> 16) & 0xFF) / 255.0
    let g = CGFloat((argb >> 8) & 0xFF) / 255.0
    let b = CGFloat(argb & 0xFF) / 255.0
    return UIColor(red: r, green: g, blue: b, alpha: 1.0)
  }
}
