<div align="center">

<h1>uart</h1>

<a href="https://github.com/OpenXiRang/xrspec"><img alt="spec" src="https://img.shields.io/badge/spec-v0.3-2E3440?style=flat-square"></a>
<img alt="lang" src="https://img.shields.io/badge/lang-BSV-4C6A92?style=flat-square">
<img alt="bus" src="https://img.shields.io/badge/bus-flat-5E81AC?style=flat-square">
<a href="LICENSE-MIT"><img alt="MIT" src="https://img.shields.io/badge/MIT-5E81AC?style=flat-square"></a>
<a href="LICENSE-APACHE"><img alt="Apache-2.0" src="https://img.shields.io/badge/Apache--2.0-6D8CB5?style=flat-square"></a>
<a href="LICENSE-MULAN"><img alt="MulanPSL-2.0" src="https://img.shields.io/badge/MulanPSL--2.0-8FC6D6?style=flat-square"></a>

<sub>UART with programmable baud, configurable FIFO depth, RS-485, Modbus-RTU, LIN and DMA support.</sub>

</div>

<hr>

<h3>Configuration</h3>

<div align="center">
<table>
<tr><th align="center" valign="middle"><small>Knob</small></th><th align="center" valign="middle"><small>Default</small></th><th align="center" valign="middle"><small>Type / Domain</small></th><th align="center" valign="middle"><small>Description</small></th></tr>
<tr><td align="center" valign="middle"><small><code>fifoDepth</code></small></td><td align="center" valign="middle"><small><code>8</code></small></td><td align="center" valign="middle"><small><code>[1, 64]</code></small></td><td align="center" valign="middle"><small>Parameter fifoDepth</small></td></tr>
<tr><td align="center" valign="middle"><small><code>parity</code></small></td><td align="center" valign="middle"><small><code>False</code></small></td><td align="center" valign="middle"><small><code>bool</code></small></td><td align="center" valign="middle"><small>Feature toggle parity</small></td></tr>
<tr><td align="center" valign="middle"><small><code>flowctrl</code></small></td><td align="center" valign="middle"><small><code>False</code></small></td><td align="center" valign="middle"><small><code>bool</code></small></td><td align="center" valign="middle"><small>Feature toggle flowctrl</small></td></tr>
<tr><td align="center" valign="middle"><small><code>rs485</code></small></td><td align="center" valign="middle"><small><code>False</code></small></td><td align="center" valign="middle"><small><code>bool</code></small></td><td align="center" valign="middle"><small>Feature toggle rs485</small></td></tr>
<tr><td align="center" valign="middle"><small><code>modbus</code></small></td><td align="center" valign="middle"><small><code>False</code></small></td><td align="center" valign="middle"><small><code>bool</code></small></td><td align="center" valign="middle"><small>Feature toggle modbus</small></td></tr>
<tr><td align="center" valign="middle"><small><code>lin</code></small></td><td align="center" valign="middle"><small><code>False</code></small></td><td align="center" valign="middle"><small><code>bool</code></small></td><td align="center" valign="middle"><small>Feature toggle lin</small></td></tr>
<tr><td align="center" valign="middle"><small><code>dmaReq</code></small></td><td align="center" valign="middle"><small><code>False</code></small></td><td align="center" valign="middle"><small><code>bool</code></small></td><td align="center" valign="middle"><small>Feature toggle dmaReq</small></td></tr>
</table>
</div>

<details>
<summary><sub>Register Map</sub></summary>

<br />

<div align="center">
<table>
<tr><th align="center" valign="middle"><small>Offset</small></th><th align="center" valign="middle"><small>Register</small></th><th align="center" valign="middle"><small>Description</small></th></tr>
<tr><td align="center" valign="middle"><small><code>0x000</code></small></td><td align="center" valign="middle"><small><code>txdata</code></small></td><td align="center" valign="middle"><small>transmit data, write pushes</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x004</code></small></td><td align="center" valign="middle"><small><code>rxdata</code></small></td><td align="center" valign="middle"><small>receive data, read pops</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x008</code></small></td><td align="center" valign="middle"><small><code>txctrl</code></small></td><td align="center" valign="middle"><small>transmit control</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x00C</code></small></td><td align="center" valign="middle"><small><code>rxctrl</code></small></td><td align="center" valign="middle"><small>receive control</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x010</code></small></td><td align="center" valign="middle"><small><code>ie</code></small></td><td align="center" valign="middle"><small>interrupt enable</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x014</code></small></td><td align="center" valign="middle"><small><code>ip</code></small></td><td align="center" valign="middle"><small>interrupt pending, combinational</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x018</code></small></td><td align="center" valign="middle"><small><code>div</code></small></td><td align="center" valign="middle"><small>baud divisor</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x020</code></small></td><td align="center" valign="middle"><small><code>rs485_ctrl</code></small></td><td align="center" valign="middle"><small>RS-485 driver enable control</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x024</code></small></td><td align="center" valign="middle"><small><code>modbus_ctrl</code></small></td><td align="center" valign="middle"><small>Modbus-RTU CRC and 3.5T idle control</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x028</code></small></td><td align="center" valign="middle"><small><code>modbus_crc</code></small></td><td align="center" valign="middle"><small>Modbus-RTU hardware CRC-16 accumulator</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x02C</code></small></td><td align="center" valign="middle"><small><code>lin_ctrl</code></small></td><td align="center" valign="middle"><small>LIN break generation and detection</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x030</code></small></td><td align="center" valign="middle"><small><code>irq_set</code></small></td><td align="center" valign="middle"><small>software interrupt injection (write 1 to set)</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x034</code></small></td><td align="center" valign="middle"><small><code>irq_clr</code></small></td><td align="center" valign="middle"><small>software interrupt clear (write 1 to clear)</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x0F4</code></small></td><td align="center" valign="middle"><small><code>arch_id</code></small></td><td align="center" valign="middle"><small>architecture identifier</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x0F8</code></small></td><td align="center" valign="middle"><small><code>cap</code></small></td><td align="center" valign="middle"><small>hardware capability mask</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x0FC</code></small></td><td align="center" valign="middle"><small><code>version</code></small></td><td align="center" valign="middle"><small>IP revision identifier</small></td></tr>
</table>
</div>

</details>

<hr>

<h3>Usage</h3>

```console
$ ran lint uart
$ ran test uart
$ ran export uart -f rdl
```

<hr>

<h3>License</h3>

Licensed under [MIT](LICENSE-MIT), [Apache-2.0](LICENSE-APACHE), or [MulanPSL-2.0](LICENSE-MULAN).
