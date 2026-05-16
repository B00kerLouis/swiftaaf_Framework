import Foundation

public typealias AAFInterpolationPoint = (x: Double, y: Double)

public enum AAFInterpolationIDs {
    public static let constant = try! AUID("5b6c85a5-0ede-11d3-80a9-006008143e6f")
    public static let linear = try! AUID("5b6c85a4-0ede-11d3-80a9-006008143e6f")
    public static let bezier = try! AUID("df394eda-6ac6-4566-8dbe-f28b0bdd781a")
    public static let cubic = try! AUID("a04a5439-8a0e-4cb7-975f-a5b255866883")
}

public enum AAFInterpolation {
    public static let epsilon = 1e-10

    public static func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double {
        a + (b - a) * t
    }

    public static func cubicBezier(_ p0: Double, _ p1: Double, _ p2: Double, _ p3: Double, _ t: Double) -> Double {
        let u = 1.0 - t
        let w1 = u * u * u
        let w2 = 3.0 * u * u * t
        let w3 = 3.0 * u * t * t
        let w4 = t * t * t
        return w1 * p0 + w2 * p1 + w3 * p2 + w4 * p3
    }

    public static func validRoot(_ value: Double) -> Bool {
        value >= -epsilon && value <= 1.0 + epsilon
    }

    public static func cubeRoot(_ value: Double) -> Double {
        if value < 0.0 {
            return -pow(abs(value), 1.0 / 3.0)
        }
        return pow(value, 1.0 / 3.0)
    }

    public static func bezierCubicRoots(_ pa: Double, _ pb: Double, _ pc: Double, _ pd: Double) -> [Double] {
        var a = 3.0 * pa - 6.0 * pb + 3.0 * pc
        var b = -3.0 * pa + 3.0 * pb
        var c = pa
        let d0 = -pa + 3.0 * pb - 3.0 * pc + pd

        var result: [Double] = []
        if abs(d0) < epsilon {
            if abs(a) < epsilon {
                if abs(b) < epsilon {
                    return []
                }

                let root = -c / b
                if validRoot(root) {
                    result.append(root)
                }
                return result
            }

            let q = sqrt(b * b - 4.0 * a * c)
            let a2 = 2.0 * a
            var root = (q - b) / a2
            if validRoot(root) {
                result.append(root)
            }

            root = (-b - q) / a2
            if validRoot(root) {
                result.append(root)
            }
            return result
        }

        a /= d0
        b /= d0
        c /= d0

        let p = (3.0 * b - a * a) / 3.0
        let p3 = p / 3.0
        let q = (2.0 * a * a * a - 9.0 * a * b + 27.0 * c) / 27.0
        let q2 = q / 2.0
        let discriminant = q2 * q2 + p3 * p3 * p3

        if discriminant < 0.0 {
            let mp3 = -p / 3.0
            let mp33 = mp3 * mp3 * mp3
            let r = sqrt(mp33)
            let t = -q / (2.0 * r)
            let cosphi = max(-1.0, min(1.0, t))
            let phi = acos(cosphi)
            let crtr = cubeRoot(r)
            let t1 = 2.0 * crtr

            var root = t1 * cos(phi / 3.0) - a / 3.0
            if validRoot(root) {
                result.append(root)
            }

            root = t1 * cos((phi + 2.0 * .pi) / 3.0) - a / 3.0
            if validRoot(root) {
                result.append(root)
            }

            root = t1 * cos((phi + 4.0 * .pi) / 3.0) - a / 3.0
            if validRoot(root) {
                result.append(root)
            }
            return result
        }

        if discriminant == 0.0 {
            let u1 = q2 < 0.0 ? cubeRoot(-q2) : -cubeRoot(q2)

            var root = 2.0 * u1 - a / 3.0
            if validRoot(root) {
                result.append(root)
            }

            root = -u1 - a / 3.0
            if validRoot(root) {
                result.append(root)
            }
            return result
        }

        let sd = sqrt(discriminant)
        let u1 = cubeRoot(sd - q2)
        let v1 = cubeRoot(sd + q2)
        let root = u1 - v1 - a / 3.0
        if validRoot(root) {
            result.append(root)
        }
        return result
    }

    public static func scaleHandle(_ p0: AAFInterpolationPoint, _ p1: AAFInterpolationPoint, _ p2: AAFInterpolationPoint) -> AAFInterpolationPoint {
        let y = (p1.y - p0.y) * (p2.x - p0.x) / (p1.x - p0.x)
        return (p2.x, p0.y + y)
    }

    public static func bezierInterpolate(_ p0: AAFInterpolationPoint, _ p1: AAFInterpolationPoint, _ p2: AAFInterpolationPoint, _ p3: AAFInterpolationPoint, _ x: Double) throws -> Double {
        if p0.x >= p3.x {
            return p0.y
        }

        var adjustedP1 = p1
        if p1.x > p3.x {
            adjustedP1 = scaleHandle(p0, p1, p3)
        } else if p1.x < p0.x {
            adjustedP1 = (p0.x, p1.y)
        }

        var adjustedP2 = p2
        if p2.x < p0.x {
            adjustedP2 = scaleHandle(p3, p2, p0)
        } else if p2.x > p3.x {
            adjustedP2 = (p3.x, p2.y)
        }

        let roots = bezierCubicRoots(p0.x - x, adjustedP1.x - x, adjustedP2.x - x, p3.x - x)
        guard let root = roots.first else {
            throw AAFError.invalidValue("bezier interpolation has no root for x=\(x)")
        }

        return cubicBezier(p0.y, adjustedP1.y, adjustedP2.y, p3.y, min(1.0, max(0.0, root)))
    }

    public static func bezierInterpolateOld(_ p0: AAFInterpolationPoint, _ p1: AAFInterpolationPoint, _ p2: AAFInterpolationPoint, _ p3: AAFInterpolationPoint, _ t: Double) -> Double {
        let tLength = p3.x - p0.x
        let tDiff = t - p0.x
        let tMix = tDiff / tLength
        var guessT = tMix

        for _ in 0..<20 {
            let x = cubicBezier(p0.x, p1.x, p2.x, p3.x, guessT)
            if x == t {
                break
            }
            let offset = x - t
            guessT -= offset / tLength

            if guessT < 0.0 {
                guessT = 0.0
            }
            if guessT > 1.0 {
                guessT = 1.0
            }
        }

        return cubicBezier(p0.y, p1.y, p2.y, p3.y, guessT)
    }

    public static func signNoZero(_ value: Double) -> Int {
        value >= 0.0 ? 1 : -1
    }

    public static func calculateTangent(_ p0: AAFInterpolationPoint, _ p1: AAFInterpolationPoint, _ p2: AAFInterpolationPoint, inTangent: Bool = false) -> AAFInterpolationPoint {
        let x = p1.x
        let y = p1.y
        let px = p0.x
        let nx = p2.x
        let py = p0.y
        let ny = p2.y

        var tanX = inTangent ? 0.4 * (x - px) : 0.4 * (nx - x)
        let slope = (ny - py) / (nx - px)
        let prevSlope = (y - py) / (x - px)
        let nextSlope = (ny - y) / (nx - x)
        let tanY: Double

        if signNoZero(prevSlope) != signNoZero(nextSlope) || signNoZero(slope) != signNoZero(nextSlope) || ny == py {
            tanY = 0.0
        } else {
            let height = abs(ny - py)
            let h1 = abs(ny - y)
            let h2 = abs(y - py)
            let scale = min(h1, h2) / height * 2.0
            tanY = scale * slope * tanX
        }

        if inTangent {
            tanX *= -1.0
            return (tanX, tanY * -1.0)
        }
        return (tanX, tanY)
    }

    public static func cubicInterpolate(_ p0: AAFInterpolationPoint, _ p1: AAFInterpolationPoint, _ p2: AAFInterpolationPoint, _ p3: AAFInterpolationPoint, _ t: Double) throws -> Double {
        let tangent0 = calculateTangent(p0, p1, p2, inTangent: false)
        let tangent1 = calculateTangent(p1, p2, p3, inTangent: true)

        let outHandle = (p1.x + tangent0.x, p1.y + tangent0.y)
        let inHandle = (p2.x + tangent1.x, p2.y + tangent1.y)
        return try bezierInterpolate(p1, outHandle, inHandle, p2, t)
    }

    public static func mcTrapezoidalIntegrate(_ valueAt: (Double) throws -> Double, _ a: Double, _ b: Double, n: Int = 5) throws -> Double {
        let h = Double(b - a) / Double(n)
        var previousValue = try valueAt(a - h)
        var result = 0.0
        for i in 0..<n {
            let value = try valueAt(a + (Double(i) * h))
            result += (value + previousValue) * h * 0.5
            previousValue = value
        }
        return result
    }

    public static func integrateIter(_ valueAt: (Double) throws -> Double, start: Int, end: Int) throws -> [(time: Double, position: Double)] {
        var position = 0.0
        var result: [(time: Double, position: Double)] = []
        var t = 0.0
        for index in start..<(end - 1) {
            t = Double(index)
            position += try mcTrapezoidalIntegrate(valueAt, t - 0.5, t)
            result.append((t, position))
            t += 0.5
            position += try mcTrapezoidalIntegrate(valueAt, t - 0.5, t)
            result.append((t, position))
        }

        t += 0.5
        position += try mcTrapezoidalIntegrate(valueAt, t - 0.5, t)
        result.append((t, position))
        return result
    }
}
