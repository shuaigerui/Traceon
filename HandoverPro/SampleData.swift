import Foundation

enum SampleData {
    /// Fictional references used only by the review seed. A job the user creates will not match.
    static let references: Set<String> = ["WO-2024-1187", "RS-2024-044", "BA-2024-310", "WH-2024-077"]

    static func projects(technician: String) -> [JobProject] {
        [
            westOffice(technician),
            retail(technician),
            buildingA(technician),
            warehouse(technician),
        ]
    }

    private static func westOffice(_ technician: String) -> JobProject {
        var drops = numberedDrops(count: 84, floorBias: .west)
        let featured = drops.firstIndex(where: { $0.code == "CD-023" })!
        let when = date(18, 9, 15)
        drops[featured].events = [
            TimelineEvent(date: date(18, 10, 5), title: "Connector re-terminated", detail: "Repair by \(technician) · Photo attached", tone: .blue),
            TimelineEvent(date: date(18, 9, 34), title: "Defect created: Open pair", detail: "Pair 4–5 · Awaiting retest", tone: .fail),
            TimelineEvent(date: date(18, 9, 32), title: "Initial test failed", detail: "Wire map: Open pair · Technician-recorded", tone: .fail),
            TimelineEvent(date: when, title: "Cable installed", detail: "PP-01 / Port 23 → Office 203", tone: .neutral),
        ]
        drops[featured].tests = [
            TestEntry(
                result: "Fail",
                manufacturer: "Fluke Networks",
                model: "DSX-5000",
                serial: "DSX5-28419",
                date: date(18, 9, 32),
                technician: technician,
                testType: "Certification test",
                notes: "Open pair indicated on pins 4–5. Inspect outlet termination.",
                measurements: [
                    Measurement(name: "Cable length", value: "27.4", unit: "m"),
                    Measurement(name: "Wire map", value: "Open pair 4–5", unit: ""),
                ],
                isRetest: false
            )
        ]
        drops[featured].defect = DefectRecord(
            code: "DF-008",
            type: "Open Pair",
            severity: "High — service blocked",
            summary: "Open pair indicated on pins 4–5 during initial certification test. Inspect and re-terminate outlet connection.",
            location: "Office 203 · Wall Jack A",
            discovered: date(18, 9, 34),
            assignee: technician,
            stage: .retest,
            repair: RepairRecord(
                work: "Removed outlet faceplate and re-terminated pairs to T568B. Re-seated keystone and visually inspected all conductors.",
                date: date(18, 10, 5),
                technician: technician,
                awaitingRetest: true
            )
        )
        let dropID = drops[featured].id
        let photos = [
            EvidencePhoto(dropID: dropID, title: "Outlet before test", category: "Outlets", created: date(18, 9, 30), author: technician, style: 0),
            EvidencePhoto(dropID: dropID, title: "Tester display", category: "Defects", created: date(18, 9, 31), author: technician, style: 1),
            EvidencePhoto(dropID: dropID, title: "Open pair defect", category: "Defects", created: date(18, 9, 34), author: technician, style: 2),
            EvidencePhoto(dropID: dropID, title: "Re-termination", category: "Repairs", created: date(18, 10, 7), author: technician, style: 3),
            EvidencePhoto(dropID: nil, title: "Panel dressing", category: "Patch panels", created: date(18, 8, 40), author: technician, style: 0),
            EvidencePhoto(dropID: nil, title: "Port labeling", category: "Patch panels", created: date(18, 8, 55), author: technician, style: 3),
        ]
        return JobProject(
            name: "West Office Network Installation",
            site: "Greenpoint Tower · Level 2–4",
            client: "Northline Systems",
            reference: "WO-2024-1187",
            address: "18 Greenpoint Avenue",
            building: "Greenpoint Tower",
            notes: "After-hours access via loading dock. Comms room key held by security.",
            technician: technician,
            installDate: date(18, 8, 0),
            updatedAt: date(18, 10, 7),
            completed: false,
            completedOn: nil,
            drops: drops,
            photos: photos,
            checks: [true, true, true, true, true, true, false, true],
            clientRepresentative: "",
            clientSigned: false
        )
    }

    private static func retail(_ technician: String) -> JobProject {
        JobProject(
            name: "Retail Store Cabling Upgrade",
            site: "Meridian Plaza · Store 18",
            client: "Relay Electrical",
            reference: "RS-2024-044",
            address: "Meridian Plaza, Store 18",
            building: "Meridian Plaza",
            notes: "",
            technician: technician,
            installDate: date(11, 9, 0),
            updatedAt: date(16, 15, 0),
            completed: false,
            completedOn: nil,
            drops: numberedDrops(count: 36, floorBias: .retail),
            photos: [],
            checks: Array(repeating: false, count: 8),
            clientRepresentative: "",
            clientSigned: false
        )
    }

    private static func buildingA(_ technician: String) -> JobProject {
        JobProject(
            name: "Building A Structured Cabling",
            site: "Oakfield Campus · Building A",
            client: "Hanson IT",
            reference: "BA-2024-310",
            address: "Oakfield Campus",
            building: "Building A",
            notes: "",
            technician: technician,
            installDate: date(4, 8, 0),
            updatedAt: date(14, 16, 0),
            completed: false,
            completedOn: nil,
            drops: numberedDrops(count: 128, floorBias: .campus),
            photos: [],
            checks: Array(repeating: true, count: 8),
            clientRepresentative: "",
            clientSigned: false
        )
    }

    private static func warehouse(_ technician: String) -> JobProject {
        JobProject(
            name: "Warehouse Network Expansion",
            site: "North Yard · Warehouse 2",
            client: "Harbor Logistics",
            reference: "WH-2024-077",
            address: "North Yard",
            building: "Warehouse 2",
            notes: "",
            technician: technician,
            installDate: date(2, 8, 0),
            updatedAt: date(12, 17, 0),
            completed: true,
            completedOn: date(12, 17, 0),
            drops: numberedDrops(count: 96, floorBias: .done),
            photos: [],
            checks: Array(repeating: true, count: 8),
            clientRepresentative: "Priya Shah",
            clientSigned: true
        )
    }

    private enum Bias { case west, retail, campus, done }

    private static func numberedDrops(count: Int, floorBias: Bias) -> [CableDrop] {
        (1...count).map { number in
            let code = String(format: "CD-%03d", number)
            let status = status(number: number, count: count, bias: floorBias)
            let floor = floorName(number: number, bias: floorBias)
            let room = roomName(number: number, floor: floor, bias: floorBias)
            let outlet = outletName(number: number, bias: floorBias)
            return CableDrop(
                code: code,
                floor: floor,
                room: room,
                outlet: outlet,
                outletType: outlet == "Floor Box 1" ? "Floor box" : "Wall jack",
                panel: number > 48 ? "PP-02" : "PP-01",
                port: "\(number)",
                category: "Cat6 UTP",
                destination: "Main Comms Room",
                installStatus: floorBias == .west && status == .notTested && number % 5 == 0 ? "Planned" : "Installed",
                testStatus: status
            )
        }
    }

    private static func status(number: Int, count: Int, bias: Bias) -> DropTestStatus {
        switch bias {
        case .done:
            return .passed
        case .west:
            if number == 23 { return .retestRequired }
            if [36, 48, 61, 70].contains(number) { return .failed }
            if number >= 77 { return .notTested }
            return .passed
        case .retail:
            return [12, 28].contains(number) ? .failed : .passed
        case .campus:
            if [10, 44, 90].contains(number) { return .failed }
            if [33, 80].contains(number) { return .retestRequired }
            if number >= count - 4 { return .notTested }
            return .passed
        }
    }

    private static func floorName(number: Int, bias: Bias) -> String {
        switch bias {
        case .west:
            if number <= 30 { return "Level 2" }
            if number <= 60 { return "Level 3" }
            return "Level 4"
        case .retail:
            return "Store 18"
        case .campus:
            return "Level \(((number - 1) / 32) + 1)"
        case .done:
            return "Warehouse"
        }
    }

    private static func roomName(number: Int, floor: String, bias: Bias) -> String {
        if bias == .west {
            switch number {
            case 21: return "Office 201"
            case 22: return "Office 202"
            case 23, 24: return "Office 203"
            case 25: return "Meeting 2A"
            default: break
            }
        }
        if bias == .campus && number >= 124 { return "Room 40\((number - 123))" }
        return "\(floor) · Room \(String(format: "%02d", ((number - 1) % 20) + 1))"
    }

    private static func outletName(number: Int, bias: Bias) -> String {
        if bias == .west && number == 24 { return "Wall Jack B" }
        if bias == .west && number == 25 { return "Floor Box 1" }
        return number % 7 == 0 ? "Wall Jack B" : "Wall Jack A"
    }

    static func date(_ day: Int, _ hour: Int, _ minute: Int) -> Date {
        var components = DateComponents()
        components.calendar = Calendar(identifier: .gregorian)
        components.year = 2024
        components.month = 11
        components.day = day
        components.hour = hour
        components.minute = minute
        return components.date ?? .now
    }
}
