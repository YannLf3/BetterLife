import Foundation

/// Squelette du personnage, en coordonnées du monde : x de 0 à 1, y = hauteur au-dessus du sol.
struct FigurePose: Sendable {
    /// Longueurs du corps, en part de la largeur du dessin.
    static let torso = 0.27, upperArm = 0.14, forearm = 0.14, thigh = 0.20, shin = 0.20, headOffset = 0.095

    struct Point: Sendable {
        var x: Double, y: Double
        init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
        /// Angle en degrés : 0 = vers le bas, 90 = vers la droite, 180 = vers le haut.
        func moved(_ length: Double, _ degrees: Double) -> Point {
            let angle = degrees * .pi / 180
            return Point(x + sin(angle) * length, y - cos(angle) * length)
        }
        static func lerp(_ a: Point, _ b: Point, _ t: Double) -> Point { Point(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t) }
    }

    /// Un membre : deux angles, ou un point à atteindre (l'articulation se place toute seule).
    enum Limb: Sendable {
        case angles(Double, Double)
        /// `bend` : côté où plie le genou ou le coude (1 ou -1).
        case reach(Double, Double, bend: Double)
    }

    var hip, shoulder, head: Point
    var elbowA, handA, elbowB, handB: Point
    var kneeA, footA, kneeB, footB: Point

    /// - `hipHeight` nil : le personnage est posé au sol par son point le plus bas.
    init(hipX: Double, hipHeight: Double? = nil, torso torsoAngle: Double, head headAngle: Double? = nil,
         arms: Limb, armB: Limb? = nil, legs: Limb, legB: Limb? = nil, lift: Double = 0) {
        func build(_ hip: Point) -> FigurePose {
            let shoulder = hip.moved(Self.torso, torsoAngle)
            let (elbowA, handA) = Self.solve(shoulder, arms, Self.upperArm, Self.forearm)
            let (elbowB, handB) = Self.solve(shoulder, armB ?? arms, Self.upperArm, Self.forearm)
            let (kneeA, footA) = Self.solve(hip, legs, Self.thigh, Self.shin)
            let (kneeB, footB) = Self.solve(hip, legB ?? legs, Self.thigh, Self.shin)
            return FigurePose(hip: hip, shoulder: shoulder, head: shoulder.moved(Self.headOffset, headAngle ?? torsoAngle),
                              elbowA: elbowA, handA: handA, elbowB: elbowB, handB: handB, kneeA: kneeA, footA: footA, kneeB: kneeB, footB: footB)
        }
        if let hipHeight {
            self = build(Point(hipX, hipHeight + lift))
        } else {
            let draft = build(Point(hipX, 0))
            let lowest = min(draft.footA.y, draft.footB.y, draft.kneeA.y, draft.kneeB.y, 0)
            self = build(Point(hipX, lift - lowest))
        }
    }

    private init(hip: Point, shoulder: Point, head: Point, elbowA: Point, handA: Point, elbowB: Point, handB: Point,
                 kneeA: Point, footA: Point, kneeB: Point, footB: Point) {
        self.hip = hip; self.shoulder = shoulder; self.head = head
        self.elbowA = elbowA; self.handA = handA; self.elbowB = elbowB; self.handB = handB
        self.kneeA = kneeA; self.footA = footA; self.kneeB = kneeB; self.footB = footB
    }

    private static func solve(_ origin: Point, _ limb: Limb, _ first: Double, _ second: Double) -> (Point, Point) {
        switch limb {
        case let .angles(a, b):
            let middle = origin.moved(first, a)
            return (middle, middle.moved(second, b))
        case let .reach(x, y, bend):
            // Triangle à deux os : loi des cosinus.
            let dx = x - origin.x, dy = y - origin.y
            let distance = min(max((dx * dx + dy * dy).squareRoot(), 0.001), first + second - 0.0005)
            let direction = atan2(dx, -dy) * 180 / .pi
            let cosine = (first * first + distance * distance - second * second) / (2 * first * distance)
            let middle = origin.moved(first, direction + bend * acos(min(1, max(-1, cosine))) * 180 / .pi)
            return (middle, origin.moved(distance, direction))
        }
    }

    static func lerp(_ a: FigurePose, _ b: FigurePose, _ t: Double) -> FigurePose {
        func mix(_ key: KeyPath<FigurePose, Point>) -> Point { .lerp(a[keyPath: key], b[keyPath: key], t) }
        return FigurePose(hip: mix(\.hip), shoulder: mix(\.shoulder), head: mix(\.head), elbowA: mix(\.elbowA), handA: mix(\.handA),
                          elbowB: mix(\.elbowB), handB: mix(\.handB), kneeA: mix(\.kneeA), footA: mix(\.footA), kneeB: mix(\.kneeB), footB: mix(\.footB))
    }
}

/// Mouvement en boucle : une suite de poses, et parfois un accessoire (chaise, mur).
struct FigureMotion: Sendable {
    struct Prop: Sendable { var x: Double, width: Double, height: Double }
    var poses: [FigurePose]
    /// Secondes entre deux poses.
    var pace = 0.9
    var prop: Prop?

    func pose(at time: Double) -> FigurePose {
        let position = max(0, time) / pace
        let index = Int(position) % poses.count
        let t = position - position.rounded(.down)
        return .lerp(poses[index], poses[(index + 1) % poses.count], t * t * (3 - 2 * t))
    }

    static func motion(for exerciseID: String) -> FigureMotion { all[exerciseID] ?? all["march"]! }
    static var knownIDs: Set<String> { Set(all.keys) }

    /// Corps en ligne droite des pieds aux épaules, comme en pompe.
    private static func line(footX: Double, footY: Double = 0, shoulderY: Double, arms: FigurePose.Limb, armB: FigurePose.Limb? = nil,
                             legB: FigurePose.Limb? = nil) -> FigurePose {
        let legs = FigurePose.thigh + FigurePose.shin
        let angle = asin((shoulderY - footY) / (legs + FigurePose.torso)) * 180 / .pi
        let hip = FigurePose.Point(footX, footY).moved(legs, 90 + angle)
        return FigurePose(hipX: hip.x, hipHeight: hip.y, torso: 90 + angle, arms: arms, armB: armB,
                          legs: .angles(angle - 90, angle - 90), legB: legB)
    }

    private static let squatDown = FigurePose(hipX: 0.42, torso: 148, arms: .angles(88, 92), legs: .angles(82, -22))
    private static let squatUp = FigurePose(hipX: 0.50, torso: 178, arms: .angles(15, 25), legs: .angles(4, -4))
    private static let plankHigh = line(footX: 0.14, shoulderY: 0.275, arms: .reach(0.75, 0, bend: -1))
    private static let bridgeLegs = FigurePose.Limb.reach(0.70, 0, bend: 1)

    private static let all: [String: FigureMotion] = [
        "squat": FigureMotion(poses: [squatUp, squatDown], pace: 1.1),
        "jump-squat": FigureMotion(poses: [squatDown, FigurePose(hipX: 0.5, torso: 180, arms: .angles(-20, -10), legs: .angles(3, -6), lift: 0.12)], pace: 0.6),
        "knee-pushup": FigureMotion(poses: [
            FigurePose(hipX: 0.42, hipHeight: 0.125, torso: 125, arms: .reach(0.66, 0, bend: -1), legs: .angles(-54, -115)),
            FigurePose(hipX: 0.45, hipHeight: 0.055, torso: 101, arms: .reach(0.66, 0, bend: -1), legs: .angles(-76, -115))
        ]),
        "pushup": FigureMotion(poses: [plankHigh, line(footX: 0.14, shoulderY: 0.09, arms: .reach(0.75, 0, bend: -1))]),
        "decline-pushup": FigureMotion(poses: [
            line(footX: 0.16, footY: 0.2, shoulderY: 0.275, arms: .reach(0.80, 0, bend: -1)),
            line(footX: 0.16, footY: 0.2, shoulderY: 0.10, arms: .reach(0.80, 0, bend: -1))
        ], prop: Prop(x: 0.05, width: 0.17, height: 0.185)),
        "lunge": FigureMotion(poses: [
            FigurePose(hipX: 0.48, torso: 180, arms: .angles(8, 16), legs: .angles(3, -3)),
            FigurePose(hipX: 0.48, torso: 178, arms: .angles(8, 60), legs: .angles(82, 0), legB: .angles(-12, -80)),
            FigurePose(hipX: 0.48, torso: 180, arms: .angles(8, 16), legs: .angles(3, -3)),
            FigurePose(hipX: 0.48, torso: 178, arms: .angles(8, 60), legs: .angles(-12, -80), legB: .angles(82, 0))
        ]),
        "plank": FigureMotion(poses: [
            line(footX: 0.14, shoulderY: 0.145, arms: .angles(0, 90)), line(footX: 0.14, shoulderY: 0.155, arms: .angles(0, 90))
        ], pace: 1.6),
        "side-plank": FigureMotion(poses: [
            line(footX: 0.14, shoulderY: 0.145, arms: .angles(0, 90), armB: .angles(178, 180)),
            line(footX: 0.14, shoulderY: 0.165, arms: .angles(0, 90), armB: .angles(172, 174))
        ], pace: 1.6),
        "glute-bridge": FigureMotion(poses: [
            FigurePose(hipX: 0.44, hipHeight: 0.035, torso: -90, arms: .angles(88, 90), legs: bridgeLegs),
            FigurePose(hipX: 0.42, hipHeight: 0.16, torso: -62, head: -85, arms: .angles(80, 88), legs: bridgeLegs)
        ]),
        "single-leg-bridge": FigureMotion(poses: [
            FigurePose(hipX: 0.44, hipHeight: 0.035, torso: -90, arms: .angles(88, 90), legs: bridgeLegs, legB: .angles(118, 118)),
            FigurePose(hipX: 0.42, hipHeight: 0.16, torso: -62, head: -85, arms: .angles(80, 88), legs: bridgeLegs, legB: .angles(115, 115))
        ]),
        "crunch": FigureMotion(poses: [
            FigurePose(hipX: 0.48, hipHeight: 0.035, torso: -90, arms: .angles(100, 95), legs: .reach(0.74, 0, bend: 1)),
            FigurePose(hipX: 0.48, hipHeight: 0.035, torso: -122, arms: .angles(100, 92), legs: .reach(0.74, 0, bend: 1))
        ]),
        "bicycle-crunch": FigureMotion(poses: [
            FigurePose(hipX: 0.48, hipHeight: 0.035, torso: -124, arms: .angles(150, -120), legs: .angles(160, 70), legB: .angles(104, 100)),
            FigurePose(hipX: 0.48, hipHeight: 0.035, torso: -128, arms: .angles(150, -120), legs: .angles(104, 100), legB: .angles(160, 70))
        ], pace: 0.7),
        "superman": FigureMotion(poses: [
            FigurePose(hipX: 0.44, hipHeight: 0.035, torso: 91, arms: .angles(90, 90), legs: .angles(-90, -90)),
            FigurePose(hipX: 0.44, hipHeight: 0.035, torso: 108, arms: .angles(118, 122), legs: .angles(-105, -112))
        ], pace: 1.3),
        "jumping-jack": FigureMotion(poses: [
            FigurePose(hipX: 0.5, torso: 180, arms: .angles(12, 6), armB: .angles(-12, -6), legs: .angles(5, 4), legB: .angles(-5, -4)),
            FigurePose(hipX: 0.5, torso: 180, arms: .angles(140, 165), armB: .angles(-140, -165), legs: .angles(26, 22), legB: .angles(-26, -22), lift: 0.02)
        ], pace: 0.45),
        "mountain-climber": FigureMotion(poses: [
            line(footX: 0.14, shoulderY: 0.275, arms: .reach(0.75, 0, bend: -1), legB: .angles(68, -48)),
            FigurePose(hipX: plankHigh.hip.x, hipHeight: plankHigh.hip.y, torso: 114, arms: .reach(0.75, 0, bend: -1), legs: .angles(68, -48), legB: .angles(-66, -66))
        ], pace: 0.4),
        "high-knees": FigureMotion(poses: [
            FigurePose(hipX: 0.5, torso: 176, arms: .angles(-40, 50), armB: .angles(35, 125), legs: .angles(95, 5), legB: .angles(0, -3), lift: 0.02),
            FigurePose(hipX: 0.5, torso: 176, arms: .angles(35, 125), armB: .angles(-40, 50), legs: .angles(0, -3), legB: .angles(95, 5), lift: 0.02)
        ], pace: 0.38),
        "march": FigureMotion(poses: [
            FigurePose(hipX: 0.5, torso: 180, arms: .angles(-25, 5), armB: .angles(22, 50), legs: .angles(55, -5), legB: .angles(0, -2)),
            FigurePose(hipX: 0.5, torso: 180, arms: .angles(22, 50), armB: .angles(-25, 5), legs: .angles(0, -2), legB: .angles(55, -5))
        ], pace: 0.65),
        "chair": FigureMotion(poses: [
            FigurePose(hipX: 0.36, torso: 180, arms: .angles(20, 60), legs: .angles(88, 0)),
            FigurePose(hipX: 0.36, torso: 179, arms: .angles(22, 64), legs: .angles(88, 0))
        ], pace: 1.6, prop: Prop(x: 0.24, width: 0.07, height: 0.78)),
        "dips": FigureMotion(poses: [
            FigurePose(hipX: 0.43, hipHeight: 0.27, torso: 180, arms: .reach(0.36, 0.265, bend: -1), legs: .reach(0.75, 0, bend: 1)),
            FigurePose(hipX: 0.45, hipHeight: 0.12, torso: 180, arms: .reach(0.36, 0.265, bend: -1), legs: .reach(0.75, 0, bend: 1))
        ], prop: Prop(x: 0.12, width: 0.25, height: 0.25)),
        "burpee": FigureMotion(poses: [
            FigurePose(hipX: 0.45, torso: 180, arms: .angles(172, 178), legs: .angles(3, -5), lift: 0.08),
            FigurePose(hipX: 0.42, hipHeight: 0.19, torso: 122, arms: .reach(0.72, 0, bend: -1), legs: .reach(0.44, 0, bend: 1)),
            plankHigh,
            FigurePose(hipX: 0.42, hipHeight: 0.19, torso: 122, arms: .reach(0.72, 0, bend: -1), legs: .reach(0.44, 0, bend: 1))
        ], pace: 0.6),
        "arm-circles": FigureMotion(poses: stride(from: 0.0, to: 360, by: 45).map {
            FigurePose(hipX: 0.5, torso: 180, arms: .angles($0, $0), armB: .angles($0 + 180, $0 + 180), legs: .angles(5, 3), legB: .angles(-5, -3))
        }, pace: 0.3),
        "good-morning": FigureMotion(poses: [
            FigurePose(hipX: 0.46, torso: 180, arms: .angles(20, -60), legs: .angles(2, -2)),
            FigurePose(hipX: 0.40, torso: 108, arms: .angles(-40, -110), legs: .angles(12, 2))
        ], pace: 1.4),
        "forward-fold": FigureMotion(poses: [
            FigurePose(hipX: 0.44, torso: 62, arms: .angles(0, 0), legs: .angles(6, 0)),
            FigurePose(hipX: 0.43, torso: 42, arms: .reach(0.61, 0.02, bend: -1), legs: .angles(7, 0))
        ], pace: 2),
        "quad-stretch": FigureMotion(poses: [
            FigurePose(hipX: 0.48, torso: 180, arms: .angles(100, 100), armB: .angles(-20, -8), legs: .angles(0, 0), legB: .angles(-6, -150)),
            FigurePose(hipX: 0.48, torso: 178, arms: .angles(104, 104), armB: .angles(-22, -10), legs: .angles(0, 0), legB: .angles(-12, -158))
        ], pace: 2),
        "child-pose": FigureMotion(poses: [
            FigurePose(hipX: 0.30, hipHeight: 0.13, torso: 84, arms: .reach(0.84, 0.01, bend: 1), legs: .angles(58, -84)),
            FigurePose(hipX: 0.29, hipHeight: 0.115, torso: 80, arms: .reach(0.84, 0.01, bend: 1), legs: .angles(62, -86))
        ], pace: 2),
        "stretch": FigureMotion(poses: [
            FigurePose(hipX: 0.48, torso: 180, arms: .angles(172, 178), legs: .angles(3, -3)),
            FigurePose(hipX: 0.44, torso: 58, arms: .angles(0, 0), legs: .angles(6, 0))
        ], pace: 2.2)
    ]
}
