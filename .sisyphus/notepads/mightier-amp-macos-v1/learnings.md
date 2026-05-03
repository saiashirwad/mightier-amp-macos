F2 re-run on 2026-05-03:
- `swift build -Xswiftc -warnings-as-errors` passed.
- `swift test -Xswiftc -warnings-as-errors` passed with 102 tests.
- Production Swift sources had no `print()` calls.
- No force-unwrap syntax (`try!` / `as!` / postfix unwrap scans) was found in production Swift sources.
- `CoreBluetooth` is isolated to `Sources/MightierBLE/CoreBluetoothAdapters.swift`, which keeps the abstraction boundary intact.
