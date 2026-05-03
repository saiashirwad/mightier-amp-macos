import Foundation

let transport = StdioTransport()
let runtime = HelperRuntime(
    manager: BLEManager(central: CoreBluetoothCentralManager(queue: .main)),
    transport: transport
)

runtime.start()

while let line = readLine(strippingNewline: false), !runtime.isShuttingDown {
    runtime.handleLine(line)
}
