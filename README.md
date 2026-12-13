# ipserial

OpenXiRang `L4` 串行与现场总线外设域工作区，收敛 12 个独立可寻址逻辑包（并保留吸收变体的完整 Git 历史）：

- `uart`：通用串口控制器（支持 16550/RS-485/Modbus/LIN，吸收 `uart16550`、`pl011` 变体历史）
- `i2c`：两线串行总线控制器（吸收 `i3c`、`smbus` 变体历史）
- `spi`：SPI / QSPI / XIP 控制器（吸收 `spis` 变体历史）
- `espi`：Enhanced SPI 控制器
- `onew`：1-Wire 单总线控制器
- `ps2`：PS/2 键鼠控制器
- `iso7816`：ISO/IEC 7816 智能卡控制器
- `can`：CAN / CAN-FD 现场总线控制器
- `spacewire`：ECSS SpaceWire 航天串行链路控制器
- `mil1553`：MIL-STD-1553B 总线控制器
- `jesd204`：JESD204B/C 高速数据转换器链路控制器
- `tsi`：Tethered Serial Interface 调试串行链路控制器
