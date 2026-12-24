import SwiftUI

/// Personnage animé qui montre le mouvement. Dessiné pour BetterLife.
public struct ExerciseFigure: View {
    let motion: FigureMotion
    let color: Color
    let isAnimated: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(exerciseID: String, color: Color = Theme.load, isAnimated: Bool = true) {
        motion = .motion(for: exerciseID)
        self.color = color
        self.isAnimated = isAnimated
    }

    public var body: some View {
        Group {
            if isAnimated {
                // Réduire les animations : une pose toutes les 1,5 s au lieu d'un mouvement continu.
                TimelineView(.animation(minimumInterval: reduceMotion ? 1.5 : 1.0 / 30)) { context in
                    let time = context.date.timeIntervalSinceReferenceDate
                    canvas(reduceMotion ? motion.poses[Int(time / 1.5) % motion.poses.count] : motion.pose(at: time.truncatingRemainder(dividingBy: 3600)))
                }
            } else {
                canvas(motion.poses[min(1, motion.poses.count - 1)])
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    /// Pour les vérifications visuelles.
    public init(exerciseID: String, poseIndex: Int) {
        motion = FigureMotion(poses: [FigureMotion.motion(for: exerciseID).poses[poseIndex % FigureMotion.motion(for: exerciseID).poses.count]],
                              prop: FigureMotion.motion(for: exerciseID).prop)
        color = Theme.load
        isAnimated = false
    }

    private func canvas(_ pose: FigurePose) -> some View {
        Canvas { context, size in
            let width = size.width, ground = size.height * 0.88
            let scale = 0.82 // laisse la place aux bras levés et aux sauts
            func point(_ p: FigurePose.Point) -> CGPoint { CGPoint(x: (0.5 + (p.x - 0.5) * scale) * width, y: ground - (p.y * scale + 0.026) * width) }
            func limb(_ points: [FigurePose.Point], _ shade: Color, _ thickness: Double) {
                var path = Path()
                path.addLines(points.map(point))
                context.stroke(path, with: .color(shade), style: StrokeStyle(lineWidth: thickness * width, lineCap: .round, lineJoin: .round))
            }
            var floor = Path()
            floor.move(to: CGPoint(x: width * 0.06, y: ground + width * 0.012))
            floor.addLine(to: CGPoint(x: width * 0.94, y: ground + width * 0.012))
            context.stroke(floor, with: .color(.white.opacity(0.18)), style: StrokeStyle(lineWidth: width * 0.012, lineCap: .round))
            if let prop = motion.prop {
                let rect = CGRect(x: (0.5 + (prop.x - 0.5) * scale) * width, y: ground - prop.height * scale * width,
                                  width: prop.width * scale * width, height: prop.height * scale * width)
                context.fill(Path(roundedRect: rect, cornerRadius: width * 0.02), with: .color(.white.opacity(0.16)))
            }
            // Le côté éloigné est plus sombre : on lit la profondeur.
            let far = color.mix(with: .black, by: 0.45)
            limb([pose.shoulder, pose.elbowB, pose.handB], far, 0.05)
            limb([pose.hip, pose.kneeB, pose.footB], far, 0.062)
            limb([pose.shoulder, pose.hip], color, 0.085)
            limb([pose.hip, pose.kneeA, pose.footA], color, 0.062)
            limb([pose.shoulder, pose.elbowA, pose.handA], color.mix(with: .white, by: 0.25), 0.05)
            let head = point(pose.head), radius = width * 0.055
            context.fill(Path(ellipseIn: CGRect(x: head.x - radius, y: head.y - radius, width: radius * 2, height: radius * 2)), with: .color(color))
        }
    }
}
