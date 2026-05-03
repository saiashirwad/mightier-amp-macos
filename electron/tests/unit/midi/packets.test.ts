import { readFileSync } from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';
import {
  createBLEMIDIPacket,
  createCCMessage,
  createSysExMessage,
  createUICcMessage,
  MIDIMessageError,
  type CCMessage,
  type SysExMessage
} from '../../../src/shared/midi';

const parityRoot = path.resolve(__dirname, '../../../fixtures/parity');

describe('MIDI packet fixture parity', () => {
  it('formats CC packets with Flutter BLE MIDI timestamp bytes', () => {
    const fixture = readJson<{ examples: Array<{ controlNumber: number; value: number; bytes: number[] }> }>('midi/cc-format.json');

    for (const example of fixture.examples) {
      const message: CCMessage = createCCMessage(example.controlNumber, example.value);
      expect(message.bytes).toEqual(example.bytes);
      expect(createBLEMIDIPacket(message).bytes).toEqual(example.bytes);
    }
  });

  it('clamps UI CC values using Swift-compatible seven-bit mapping', () => {
    expect(createUICcMessage(22, 200).bytes).toEqual([128, 128, 176, 22, 127]);
    expect(createUICcMessage(22, 50, [0, 100]).bytes).toEqual([128, 128, 176, 22, 64]);
  });

  it('formats SysEx packets using Swift fixture vendor/product framing', () => {
    const fixture = readJson<{
      vendorID: number;
      productVID: number;
      examples: Array<{ deviceMessageId: number; sysExMsgId: number; payload: number[]; bytes: number[] }>;
    }>('midi/sysex-examples.json');

    for (const example of fixture.examples) {
      const message: SysExMessage = createSysExMessage({
        vendorID: fixture.vendorID,
        productVID: fixture.productVID,
        sysExMessageID: example.sysExMsgId,
        deviceMessageID: example.deviceMessageId,
        payload: example.payload
      });

      expect(message.bytes).toEqual(example.bytes);
      expect(createBLEMIDIPacket(message).bytes).toEqual(example.bytes);
    }
  });

  it('throws Swift-shaped MIDI errors for invalid values', () => {
    expect(() => createCCMessage(128, 0)).toThrow(MIDIMessageError);
    expect(() => createSysExMessage({ deviceMessageID: 1, payload: [] })).toThrow(MIDIMessageError);
  });
});

function readJson<T>(relativePath: string): T {
  return JSON.parse(readFileSync(path.join(parityRoot, relativePath), 'utf8')) as T;
}
