<div align="center">

<h1>ipserial</h1>

<a href="https://github.com/OpenXiRang/xrspec"><img alt="spec" src="https://img.shields.io/badge/spec-v2.0.0-4C6A92?style=flat-square"></a>
<img alt="layer" src="https://img.shields.io/badge/layer-L4-2E3440?style=flat-square">
<a href="LICENSE-MIT"><img alt="MIT" src="https://img.shields.io/badge/MIT-5E81AC?style=flat-square"></a>
<a href="LICENSE-APACHE"><img alt="Apache-2.0" src="https://img.shields.io/badge/Apache--2.0-6D8CB5?style=flat-square"></a>
<a href="LICENSE-MULAN"><img alt="MulanPSL-2.0" src="https://img.shields.io/badge/MulanPSL--2.0-8FC6D6?style=flat-square"></a>

<sub>Shift · Frame · Bridge — UART, SPI, I2C, CAN, SpaceWire, JESD204, and fieldbuses. (14 packages).</sub>

</div>

<hr>

<h3>Packages</h3>

<div align="center">
<table>
<tr><th align="center" valign="middle"><small><small>Package</small></small></th><th align="center" valign="middle"><small><small>Maturity</small></small></th><th align="center" valign="middle"><small><small>Summary</small></small></th></tr>
<tr><td align="center" valign="middle"><small><small><code>can</code></small></small></td><td align="center" valign="middle"><small><small><code>formal</code></small></small></td><td align="center" valign="middle"><small><small>Classical CAN 2.0B controller with standard and extended frames, automatic retransmission, fault confinement and optional acceptance filter.</small></small></td></tr>
<tr><td align="center" valign="middle"><small><small><code>canxl</code></small></small></td><td align="center" valign="middle"><small><small><code>formal</code></small></small></td><td align="center" valign="middle"><small><small>ISO 11898-1:2024 CAN-XL controller (2048B payload, cascaded 13-bit PCRC + 32-bit FCRC, dual bitrate) with SENT nibble decoder.</small></small></td></tr>
<tr><td align="center" valign="middle"><small><small><code>espi</code></small></small></td><td align="center" valign="middle"><small><small><code>formal</code></small></small></td><td align="center" valign="middle"><small><small>Enhanced SPI host and target peripheral responder supporting Peripheral, Virtual Wire, OOB FIFO, Flash proxy, CRC-8, and optional LPC POST port 80h.</small></small></td></tr>
<tr><td align="center" valign="middle"><small><small><code>i2c</code></small></small></td><td align="center" valign="middle"><small><small><code>formal</code></small></small></td><td align="center" valign="middle"><small><small>I2C master and slave with stretch timeout, 9-clock bus recovery and DMA support.</small></small></td></tr>
<tr><td align="center" valign="middle"><small><small><code>iso7816</code></small></small></td><td align="center" valign="middle"><small><small><code>formal</code></small></small></td><td align="center" valign="middle"><small><small>Smartcard UART reader and card-side APDU responder with Fi/Di ETU baud generator, cold ATR, even parity check, and T=0/T=1 LRC framing.</small></small></td></tr>
<tr><td align="center" valign="middle"><small><small><code>jesd204</code></small></small></td><td align="center" valign="middle"><small><small><code>formal</code></small></small></td><td align="center" valign="middle"><small><small>JESD204B TX/RX CGS/ILA/DATA synchronization FSM and scrambler wrapped onto Avalon-MM.</small></small></td></tr>
<tr><td align="center" valign="middle"><small><small><code>mil1553</code></small></small></td><td align="center" valign="middle"><small><small><code>formal</code></small></small></td><td align="center" valign="middle"><small><small>MIL-STD-1553B BC/RT/BM controller with 20-bit Manchester frame odd parity, subaddress bank, and dual Bus A/B failover.</small></small></td></tr>
<tr><td align="center" valign="middle"><small><small><code>onew</code></small></small></td><td align="center" valign="middle"><small><small><code>formal</code></small></small></td><td align="center" valign="middle"><small><small>1-Wire master and 64-bit ROM slave responder with reset, bit/byte operations, CRC-8, software IRQ injection and ID registers.</small></small></td></tr>
<tr><td align="center" valign="middle"><small><small><code>ps2</code></small></small></td><td align="center" valign="middle"><small><small><code>formal</code></small></small></td><td align="center" valign="middle"><small><small>PS/2 host and keyboard/mouse device responder with RX/TX, software IRQ injection and ID registers.</small></small></td></tr>
<tr><td align="center" valign="middle"><small><small><code>spacewire</code></small></small></td><td align="center" valign="middle"><small><small><code>formal</code></small></small></td><td align="center" valign="middle"><small><small>SpaceWire link FSM with flow-control token credits (0..56), N-Char/EOP framing, and optional Time-Code channel.</small></small></td></tr>
<tr><td align="center" valign="middle"><small><small><code>spi</code></small></small></td><td align="center" valign="middle"><small><small><code>formal</code></small></small></td><td align="center" valign="middle"><small><small>SPI master/slave/dual-role controller, one to eight data lines, with XIP, internal loopback, DMA, and SymbiYosys slave Hi-Z proof.</small></small></td></tr>
<tr><td align="center" valign="middle"><small><small><code>spis</code></small></small></td><td align="center" valign="middle"><small><small><code>formal</code></small></small></td><td align="center" valign="middle"><small><small>SPI slave target controller variant with full-duplex shift engine and FIFO over RegIf.</small></small></td></tr>
<tr><td align="center" valign="middle"><small><small><code>tsi</code></small></small></td><td align="center" valign="middle"><small><small><code>formal</code></small></small></td><td align="center" valign="middle"><small><small>TestchipIP TSI host and target frame serializer/checker with Gf2 CRC-32 and beat bounds in BSV and BH.</small></small></td></tr>
<tr><td align="center" valign="middle"><small><small><code>uart</code></small></small></td><td align="center" valign="middle"><small><small><code>formal</code></small></small></td><td align="center" valign="middle"><small><small>UART with programmable baud, configurable FIFO depth, RS-485, Modbus-RTU, LIN and DMA support.</small></small></td></tr>
</table>
</div>

<h3>Verify</h3>

```console
$ ran lint <package>
$ ran test <package>
```

<hr>

<h3>License</h3>

Licensed under [MIT](LICENSE-MIT), [Apache-2.0](LICENSE-APACHE), or [MulanPSL-2.0](LICENSE-MULAN).
