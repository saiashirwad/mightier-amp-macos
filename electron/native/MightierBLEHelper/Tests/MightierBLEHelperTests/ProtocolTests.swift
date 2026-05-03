import Foundation
import Testing
@testable import MightierBLEHelper

@Test func jsonLinesEncodeDecodeRoundTripForRequests() throws {
    let request = commandRequest(id: "scan-1", payload: .scanStart(ScanStartPayload(allowDuplicates: false, scanTimeoutMs: 250)))
    let line = try JSONLinesProtocolCodec.encodeLine(.request(request))

    #expect(line.hasSuffix("\n"))
    #expect(!line.dropLast().contains("\n"))
    #expect(try JSONLinesProtocolCodec.decodeLine(line) == .request(request))
}

@Test func jsonLinesRejectMalformedNonLineInput() {
    #expect(throws: ProtocolDecodeError.malformedLine("Protocol lines must end with LF.")) {
        _ = try JSONLinesProtocolCodec.decodeLine("{}")
    }
    #expect(throws: ProtocolDecodeError.malformedLine("Protocol lines must contain one JSON object.")) {
        _ = try JSONLinesProtocolCodec.decodeLine("\n")
    }
}

@Test func helperHandshakeAdvertisesProtocolOnlyStdoutAndStderrDiagnostics() throws {
    let line = try JSONLinesProtocolCodec.encodeLine(ProtocolMessageFactory.helperHandshake())
    let decoded = try JSONLinesProtocolCodec.decodeLine(line)
    guard case let .handshake(handshake) = decoded else {
        Issue.record("Expected helper handshake")
        return
    }

    #expect(handshake.capabilities?.stdoutProtocolOnly == true)
    #expect(handshake.capabilities?.diagnosticsStream == "stderr")
    #expect(handshake.capabilities?.midi.serviceUUID == MightierBLEConstants.midiServiceUUID)
    #expect(handshake.capabilities?.midi.characteristicUUID == MightierBLEConstants.midiCharacteristicUUID)
}

@Test func runtimeSendsOnlyProtocolMessagesForNormalStdoutPathAndKeepsLogsSeparate() throws {
    let central = FakeCentral(state: .poweredOn)
    let manager = BLEManager(central: central, scheduler: TestScheduler())
    let transport = RecordingTransport()
    let runtime = HelperRuntime(manager: manager, transport: transport)

    runtime.start()
    runtime.handle(commandRequest(id: "scan-1", payload: .scanStart(ScanStartPayload(allowDuplicates: nil, scanTimeoutMs: 100))))

    #expect(transport.messages.count == 4)
    #expect(transport.diagnostics.isEmpty)
    #expect(response(id: "scan-1", in: transport.messages)?.ok == true)
    for message in transport.messages {
        #expect(try JSONLinesProtocolCodec.encodeLine(message).hasSuffix("\n"))
    }
}

@Test func decodeErrorsAreLoggedToDiagnosticsInsteadOfProtocolMessages() {
    let central = FakeCentral(state: .poweredOn)
    let manager = BLEManager(central: central, scheduler: TestScheduler())
    let transport = RecordingTransport()
    let runtime = HelperRuntime(manager: manager, transport: transport)

    runtime.handleLine("not-json\n")

    #expect(transport.messages.isEmpty)
    #expect(transport.diagnostics.count == 1)
    #expect(transport.diagnostics[0].contains("Unexpected protocol error"))
}
