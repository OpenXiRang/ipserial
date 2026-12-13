# smbus

Intel PIIX4 / ICH9 SMBus Host Controller IP (`RegIf` APB4 slave).

## Features

- `HST_STS` (`BUSY`, `INTR`, `DEV_ERR`, `PEC_ERR`), `HST_CNT` (`START`, `SMB_CMD`, `PEC_EN`, `INTREN`), `HST_CMD`, `XMIT_SLVA`, `HST_D0`/`HST_D1`.
- Virtual SPD EEPROM target responding at 7-bit address `0x50` (Quick/Byte/ByteData/WordData R/W), while unknown targets assert `DEV_ERR` NACK.
- Optional CRC-8 Packet Error Checking (`pec` feature) over SMBus polynomial `0x07`.
