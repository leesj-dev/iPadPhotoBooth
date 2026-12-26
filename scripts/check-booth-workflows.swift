import UIKit
import BoothCore

@main struct BoothWorkflowCheck {
    @MainActor static func main() throws {
        // This executable runs only inside a simulator with a separate test bundle identifier.
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("booth-workflow-\(UUID())")
        let sessions = root.appendingPathComponent("Application Support/BoothSessions")
        let archiveRoot = root.appendingPathComponent("Documents/완성 사진")
        precondition(Bundle.main.bundleIdentifier == "dev.local.booth-workflow-check")
        defer { try? fm.removeItem(at: root) }
        let store = try SessionStore(root: sessions)
        for count in [4, 5, 8] {
            var imported = BoothSession()
            imported.importedFromLibrary = true
            for index in 0..<count {
                let receipt = PendingShot(index: index)
                imported.pendingShot = receipt
                let data = PhotoRenderer.demoJPEG(index: index)
                let name = "\(receipt.id).jpg"
                _ = try store.saveImage(data, name: name, session: imported)
                try imported.append(Shot(id: receipt.id, index: index, file: name, sourceName: "gallery.jpg",
                                         byteCount: data.count, transferSeconds: 0, digest: PhotoRenderer.digest(data)))
            }
            try store.save(imported)
            let model = BoothModel(storageRoot: root)
            precondition(!model.restoreFailed && model.stage == .selection && !model.canStart)
            for shot in model.session.shots.prefix(4).reversed() { model.toggle(shot.id) }
            if count == 4 {
                try fm.removeItem(at: archiveRoot)
                try Data("blocked directory".utf8).write(to: archiveRoot)
                model.compose()
                precondition(model.stage == .selection && !model.compositeSaved && model.message != nil)
                try fm.removeItem(at: archiveRoot)
                _ = try PhotoArchive(root: archiveRoot)
                print("PASS failed mandatory archive blocks completion without discarding source photos")
                try fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: archiveRoot.path)
                let unsaved = BoothModel(storageRoot: root)
                precondition(!unsaved.restoreFailed && unsaved.stage == .selection && !unsaved.compositeSaved && unsaved.message != nil)
                precondition(unsaved.session.shots.count == count && unsaved.session.selection.count == 4)
                try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: archiveRoot.path)
                print("PASS relaunch after a failed archive keeps the session usable")
            }
            model.compose()
            precondition(model.stage == .preview && model.compositeSaved && model.composite != nil)
            let archived = model.savedPhotos
            precondition(!archived.isEmpty)
            let bytes = try archived.map { try Data(contentsOf: $0.url) }
            let relaunched = BoothModel(storageRoot: root)
            precondition(relaunched.stage == .preview && relaunched.compositeSaved)
            var draft = relaunched.customization
            draft.headerTitle = "workflow check"
            try relaunched.saveCustomization(draft, overlayData: nil)
            precondition(relaunched.stage == .selection)
            relaunched.newGuest(demo: true)
            precondition(relaunched.session.shots.isEmpty && relaunched.stage == .welcome)
            for (photo, expected) in zip(archived, bytes) {
                let actual = try Data(contentsOf: photo.url)
                precondition(actual == expected)
            }
            print("PASS \(count) imported photos restore directly to selection, compose, archive, relaunch, survive customization and new guest")
        }
    }
}
