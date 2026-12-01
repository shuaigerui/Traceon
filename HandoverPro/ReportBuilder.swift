import UIKit

enum ReportBuilder {
    struct File {
        var url: URL
        var pages: Int
        var byteCount: Int
    }

    static func make(kind: ExportKind, project: JobProject?, projects: [JobProject], options: ReportOptions = .standard) throws -> File {
        switch kind {
        case .pdfHandover:
            guard let project else { throw CocoaError(.fileNoSuchFile) }
            return try pdf(project: project, title: project.name, sections: handoverSections(project, options: options), sample: project.isSample)
        case .csvRegister:
            guard let project else { throw CocoaError(.fileNoSuchFile) }
            return try csv(project)
        case .multiProject:
            return try pdf(project: projects.first, title: "Portfolio quality summary", sections: projects.map { summarySection($0) }, sample: projects.contains(where: \.isSample))
        case .labelSheet:
            guard let project else { throw CocoaError(.fileNoSuchFile) }
            return try labels(project)
        }
    }

    private static func handoverSections(_ project: JobProject, options: ReportOptions) -> [Section] {
        var sections = [summarySection(project)]
        let rows = project.drops.map { drop in
            "\(drop.code)    \(drop.room)    \(drop.outlet)    \(drop.panelPort)    \(drop.testStatus.title)"
        }
        stride(from: 0, to: max(rows.count, 1), by: 18).forEach { start in
            let slice = rows[start..<min(start + 18, rows.count)]
            sections.append(Section(heading: "Cable register", lines: slice.isEmpty ? ["No cable drops recorded"] : Array(slice)))
        }
        if options.tests {
            let lines = project.drops.flatMap { drop in
                drop.tests.map { test in
                    "\(drop.code)  \(test.result)  \(test.manufacturer) \(test.model)  \(Formatters.stamp.string(from: test.date))"
                }
            }
            sections.append(Section(heading: "Test evidence", lines: lines.isEmpty ? ["No test results recorded"] : lines))
        }
        if options.defects {
            let lines = project.drops.compactMap { drop -> String? in
                guard let defect = drop.defect else { return nil }
                let state = defect.stage == .closed ? "Closed" : "Open"
                return "\(defect.code)  \(drop.code)  \(defect.type)  \(state)  \(defect.summary)"
            }
            sections.append(Section(heading: "Defect history", lines: lines.isEmpty ? ["No defects recorded"] : lines))
        }
        if options.photos {
            let lines = project.photos.map { "\($0.title) · \($0.category) · \(Formatters.stamp.string(from: $0.created))" }
            sections.append(Section(heading: "Photo evidence index", lines: lines.isEmpty ? ["No photos attached"] : lines))
        }
        return sections
    }

    private static func summarySection(_ project: JobProject) -> Section {
        var lines = [
            project.site,
            "Client  \(project.client)",
            "Reference  \(project.reference)",
            "Drops  \(project.drops.count)    Passed  \(project.passCount)    Failed  \(project.failCount)    Not tested  \(project.pendingCount)",
            "Open defects  \(project.openDefects)",
        ]
        if project.isSample {
            lines.insert("Sample data — example record, not a live customer job", at: 0)
        }
        return Section(heading: project.name, lines: lines)
    }

    private struct Section {
        var heading: String
        var lines: [String]
    }

    private static func pdf(project: JobProject?, title: String, sections: [Section], sample: Bool = false) throws -> File {
        let page = CGRect(x: 0, y: 0, width: 595, height: 842)
        let renderer = UIGraphicsPDFRenderer(bounds: page)
        var pages = 0
        let data = renderer.pdfData { context in
            var y: CGFloat = 0
            func begin() {
                context.beginPage()
                pages += 1
                y = 48
                draw("CABLE HANDOVER PRO", at: CGRect(x: 40, y: 24, width: 400, height: 14), font: .systemFont(ofSize: 9, weight: .heavy), color: UIColor(red: 0.95, green: 0.64, blue: 0.23, alpha: 1))
                draw("STRUCTURED CABLING HANDOVER", at: CGRect(x: 250, y: 24, width: 300, height: 14), font: .systemFont(ofSize: 8, weight: .bold), color: .darkGray, align: .right)
            }
            begin()
            if sample {
                draw("SAMPLE DATA — example records for review, not a live customer job", at: CGRect(x: 40, y: y, width: 515, height: 16), font: .systemFont(ofSize: 10, weight: .bold), color: UIColor(red: 0.54, green: 0.31, blue: 0.07, alpha: 1))
                y += 22
            }
            draw(title, at: CGRect(x: 40, y: y, width: 515, height: 64), font: .systemFont(ofSize: 26, weight: .bold), color: UIColor(red: 0.08, green: 0.16, blue: 0.25, alpha: 1))
            y += 70
            if let project {
                draw("\(project.site)", at: CGRect(x: 40, y: y, width: 515, height: 18), font: .systemFont(ofSize: 12), color: .darkGray)
                y += 22
                draw("Prepared \(Formatters.full.string(from: Date()))", at: CGRect(x: 40, y: y, width: 515, height: 16), font: .systemFont(ofSize: 11), color: .gray)
                y += 28
            }
            for section in sections {
                if y > 760 { begin() }
                draw(section.heading, at: CGRect(x: 40, y: y, width: 515, height: 20), font: .systemFont(ofSize: 13, weight: .bold), color: UIColor(red: 0.14, green: 0.45, blue: 0.78, alpha: 1))
                y += 22
                for line in section.lines {
                    if y > 790 { begin() }
                    draw(line, at: CGRect(x: 40, y: y, width: 515, height: 16), font: .systemFont(ofSize: 10), color: .black)
                    y += 16
                }
                y += 12
            }
            draw("Page \(pages)", at: CGRect(x: 40, y: 812, width: 515, height: 14), font: .systemFont(ofSize: 8), color: .gray, align: .right)
        }
        let url = try write(data: data, name: sanitized(title), ext: "pdf")
        return File(url: url, pages: pages, byteCount: data.count)
    }

    private static func csv(_ project: JobProject) throws -> File {
        var lines = ["Cable ID,Floor,Room,Outlet,Outlet Type,Patch Panel,Port,Category,Destination,Install Status,Test Status"]
        if project.isSample {
            lines.insert("# Sample data for review. Example records, not a live customer job.", at: 0)
        }
        for drop in project.drops {
            lines.append([
                drop.code, drop.floor, drop.room, drop.outlet, drop.outletType,
                drop.panel, drop.port, drop.category, drop.destination,
                drop.installStatus, drop.testStatus.title,
            ].map(csvEscape).joined(separator: ","))
        }
        let data = Data(lines.joined(separator: "\n").utf8)
        let url = try write(data: data, name: sanitized(project.name) + "_Register", ext: "csv")
        return File(url: url, pages: 1, byteCount: data.count)
    }

    private static func labels(_ project: JobProject) throws -> File {
        let rows = project.drops.map { "\($0.code)  \($0.room)  \($0.panelPort)" }
        return try pdf(project: project, title: "\(project.name) labels", sections: [Section(heading: "Cable labels", lines: rows)], sample: project.isSample)
    }

    private static func csvEscape(_ value: String) -> String {
        guard value.contains(",") || value.contains("\"") || value.contains("\n") else { return value }
        return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    private static func sanitized(_ name: String) -> String {
        let cleaned = name.replacingOccurrences(of: " ", with: "_").filter { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" }
        return cleaned.isEmpty ? "Handover" : cleaned
    }

    private static func write(data: Data, name: String, ext: String) throws -> URL {
        let folder = AppStore.exportsFolder()
        let url = folder.appendingPathComponent("\(name)_\(Int(Date().timeIntervalSince1970)).\(ext)")
        try data.write(to: url, options: .atomic)
        return url
    }

    private static func draw(_ text: String, at rect: CGRect, font: UIFont, color: UIColor, align: NSTextAlignment = .left) {
        let style = NSMutableParagraphStyle()
        style.alignment = align
        text.draw(in: rect, withAttributes: [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: style,
        ])
    }
}
