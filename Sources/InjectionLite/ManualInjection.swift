#if DEBUG && os(macOS)
import Foundation

/// Explicit entry points for the local Tunefuse developer target.
/// The host serializes calls and applies the result on the main actor.
public enum ManualInjection {
    public static func compile(source: URL, buildLog: URL, outputDirectory: URL,
                               signingIdentity: String) throws -> URL {
        // Only this build's logs and this process's compiler arguments are eligible.
        FileWatcher.derivedLog = buildLog.path
        var compiler = Recompiler()
        compiler.longTermCache = NSMutableDictionary()
        compiler.tmpdir = outputDirectory.path + "/"
        guard let library = compiler.recompile(source: source.path, dylink: true) else {
            throw Failure.compile
        }
        let signer = Process()
        signer.executableURL = URL(fileURLWithPath: "/usr/bin/codesign")
        signer.arguments = ["--force", "--sign", signingIdentity, "--timestamp=none", library]
        try signer.run()
        signer.waitUntilExit()
        guard signer.terminationStatus == 0 else { throw Failure.sign }
        return URL(fileURLWithPath: library)
    }

    @MainActor
    public static func apply(library: URL) throws {
        var reloader = Reloader()
        guard reloader.loadAndPatch(in: library.path) != nil else { throw Failure.load }
    }
}

private extension ManualInjection {
    enum Failure: LocalizedError {
        case compile, sign, load

        var errorDescription: String? {
            switch self {
            case .compile: "Swift recompilation or linking failed. See the app console."
            case .sign: "Signing the replacement library failed. See the app console."
            case .load: "Loading the replacement library failed. See the app console."
            }
        }
    }
}
#endif
