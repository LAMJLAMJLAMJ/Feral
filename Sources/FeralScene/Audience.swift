import Foundation

/// Where the audience is: an area on the plan, a polygon of corners in order round it. Each corner's
/// z is ear height there (raked seating rises from front to back), and the area's ear height in
/// between is the plane that best fits the corners. Robin Plus groups time their speakers from
/// seats sampled over every area.
public struct AudienceArea: Codable, Equatable, Identifiable {
    public var id: UUID
    public var name: String
    public var corners: [Position]

    public init(id: UUID = UUID(), name: String, corners: [Position]) {
        self.id = id; self.name = name; self.corners = corners
    }

    /// A rectangle in plan, x from `x0` to `x1` and y from `y0` to `y1`, at one ear height.
    public static func rectangle(name: String, x0: Double, x1: Double, y0: Double, y1: Double, earHeight: Double = 1.2) -> AudienceArea {
        AudienceArea(name: name, corners: [Position(x0, y0, earHeight), Position(x1, y0, earHeight),
                                           Position(x1, y1, earHeight), Position(x0, y1, earHeight)])
    }

    enum CodingKeys: String, CodingKey { case id, name, corners }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Audience"
        corners = try c.decode([Position].self, forKey: .corners)
    }

    /// The area in plan, in square metres (0 for a polygon that folds onto itself).
    public var area: Double {
        var a = 0.0
        for i in corners.indices {
            let p = corners[i], q = corners[(i + 1) % corners.count]
            a += p.x * q.y - q.x * p.y
        }
        return abs(a) / 2
    }

    public func check() throws {
        guard corners.count >= 3, corners.count <= 64 else {
            throw ConfigError("audience area \(name) needs from 3 to 64 corners")
        }
        for p in corners where !(p.x.isFinite && p.y.isFinite && p.z.isFinite && abs(p.x) < 10_000 && abs(p.y) < 10_000 && abs(p.z) < 10_000) {
            throw ConfigError("audience area \(name): corners must be finite and within 10 km")
        }
        guard area >= 0.01 else { throw ConfigError("audience area \(name) has no area (its corners are in a line)") }
        guard area <= 1_000_000 else { throw ConfigError("audience area \(name) is bigger than a square kilometre") }
    }

    /// Ear height at (x, y): the least-squares plane through the corners (their mean if they are in a line).
    public func earHeight(x: Double, y: Double) -> Double {
        let n = Double(corners.count)
        let mx = corners.map(\.x).reduce(0, +) / n, my = corners.map(\.y).reduce(0, +) / n
        let mz = corners.map(\.z).reduce(0, +) / n
        var sxx = 0.0, sxy = 0.0, syy = 0.0, sxz = 0.0, syz = 0.0
        for p in corners {
            let dx = p.x - mx, dy = p.y - my, dz = p.z - mz
            sxx += dx * dx; sxy += dx * dy; syy += dy * dy; sxz += dx * dz; syz += dy * dz
        }
        let det = sxx * syy - sxy * sxy
        guard abs(det) > 1e-9 else { return mz }
        let a = (sxz * syy - syz * sxy) / det, b = (syz * sxx - sxz * sxy) / det
        return mz + a * (x - mx) + b * (y - my)
    }

    /// Whether (x, y) is inside the polygon in plan.
    public func contains(x: Double, y: Double) -> Bool {
        var inside = false
        var j = corners.count - 1
        for i in corners.indices {
            let a = corners[i], b = corners[j]
            if (a.y > y) != (b.y > y), x < (b.x - a.x) * (y - a.y) / (b.y - a.y) + a.x { inside.toggle() }
            j = i
        }
        return inside
    }

    /// Seats to time from: every half metre or so along the edges, and a grid inside (1 m, coarser
    /// for a very big area so there are about 2000 at most), at ear height. The latest a speaker may
    /// play is smooth across an area, so this lands within a fraction of a millisecond of the exact
    /// answer.
    public func seats() -> [Position] {
        guard corners.count >= 3 else { return [] }
        var seats: [Position] = []
        for i in corners.indices {
            let p = corners[i], q = corners[(i + 1) % corners.count]
            let length = ((q.x - p.x) * (q.x - p.x) + (q.y - p.y) * (q.y - p.y)).squareRoot()
            let steps = min(400, max(1, Int((length / 0.5).rounded(.up))))
            for s in 0..<steps {
                let t = Double(s) / Double(steps)
                let x = p.x + (q.x - p.x) * t, y = p.y + (q.y - p.y) * t
                seats.append(Position(x, y, earHeight(x: x, y: y)))
            }
        }
        let spacing = max(1, (area / 2000).squareRoot())
        let xs = corners.map(\.x), ys = corners.map(\.y)
        var y = ys.min()! + spacing / 2
        while y < ys.max()! {
            var x = xs.min()! + spacing / 2
            while x < xs.max()! {
                if contains(x: x, y: y) { seats.append(Position(x, y, earHeight(x: x, y: y))) }
                x += spacing
            }
            y += spacing
        }
        return seats
    }
}
