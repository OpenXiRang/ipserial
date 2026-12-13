<div align="center">

<h1>spi</h1>

<a href="https://github.com/OpenXiRang/xrspec"><img alt="spec" src="https://img.shields.io/badge/spec-v0.3-2E3440?style=flat-square"></a>
<img alt="lang" src="https://img.shields.io/badge/lang-BSV-4C6A92?style=flat-square">
<img alt="bus" src="https://img.shields.io/badge/bus-flat-5E81AC?style=flat-square">
<a href="LICENSE-MIT"><img alt="MIT" src="https://img.shields.io/badge/MIT-5E81AC?style=flat-square"></a>
<a href="LICENSE-APACHE"><img alt="Apache-2.0" src="https://img.shields.io/badge/Apache--2.0-6D8CB5?style=flat-square"></a>
<a href="LICENSE-MULAN"><img alt="MulanPSL-2.0" src="https://img.shields.io/badge/MulanPSL--2.0-8FC6D6?style=flat-square"></a>

<sub>SPI master, one to eight data lines, with internal loopback and DMA support.</sub>

</div>

<hr>

<h3>Configuration</h3>

<div align="center">
<table>
<tr><th align="center" valign="middle"><small>Knob</small></th><th align="center" valign="middle"><small>Default</small></th><th align="center" valign="middle"><small>Type / Domain</small></th><th align="center" valign="middle"><small>Description</small></th></tr>
<tr><td align="center" valign="middle"><small><code>fifoDepth</code></small></td><td align="center" valign="middle"><small><code>8</code></small></td><td align="center" valign="middle"><small><code>[1, 64]</code></small></td><td align="center" valign="middle"><small>Parameter fifoDepth</small></td></tr>
<tr><td align="center" valign="middle"><small><code>csWidth</code></small></td><td align="center" valign="middle"><small><code>1</code></small></td><td align="center" valign="middle"><small><code>[1, 8]</code></small></td><td align="center" valign="middle"><small>Parameter csWidth</small></td></tr>
<tr><td align="center" valign="middle"><small><code>lines</code></small></td><td align="center" valign="middle"><small><code>1</code></small></td><td align="center" valign="middle"><small><code>[1, 2, 4, 8]</code></small></td><td align="center" valign="middle"><small>Parameter lines</small></td></tr>
<tr><td align="center" valign="middle"><small><code>loopback</code></small></td><td align="center" valign="middle"><small><code>False</code></small></td><td align="center" valign="middle"><small><code>bool</code></small></td><td align="center" valign="middle"><small>Feature toggle loopback</small></td></tr>
<tr><td align="center" valign="middle"><small><code>dmaReq</code></small></td><td align="center" valign="middle"><small><code>False</code></small></td><td align="center" valign="middle"><small><code>bool</code></small></td><td align="center" valign="middle"><small>Feature toggle dmaReq</small></td></tr>
</table>
</div>

<details>
<summary><sub>Register Map</sub></summary>

<br />

<div align="center">
<table>
<tr><th align="center" valign="middle"><small>Offset</small></th><th align="center" valign="middle"><small>Register</small></th><th align="center" valign="middle"><small>Description</small></th></tr>
<tr><td align="center" valign="middle"><small><code>0x000</code></small></td><td align="center" valign="middle"><small><code>sckdiv</code></small></td><td align="center" valign="middle"><small>clock divisor</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x004</code></small></td><td align="center" valign="middle"><small><code>sckmode</code></small></td><td align="center" valign="middle"><small>clock polarity and phase</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x010</code></small></td><td align="center" valign="middle"><small><code>csid</code></small></td><td align="center" valign="middle"><small>chip select index</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x014</code></small></td><td align="center" valign="middle"><small><code>csdef</code></small></td><td align="center" valign="middle"><small>chip select inactive levels</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x018</code></small></td><td align="center" valign="middle"><small><code>csmode</code></small></td><td align="center" valign="middle"><small>chip select behaviour</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x028</code></small></td><td align="center" valign="middle"><small><code>delay0</code></small></td><td align="center" valign="middle"><small>chip select to clock, and clock to chip select release</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x02C</code></small></td><td align="center" valign="middle"><small><code>delay1</code></small></td><td align="center" valign="middle"><small>chip select inactive time, and gap between held frames</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x040</code></small></td><td align="center" valign="middle"><small><code>fmt</code></small></td><td align="center" valign="middle"><small>frame format</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x048</code></small></td><td align="center" valign="middle"><small><code>txdata</code></small></td><td align="center" valign="middle"><small>transmit, write pushes</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x04C</code></small></td><td align="center" valign="middle"><small><code>rxdata</code></small></td><td align="center" valign="middle"><small>receive, read pops</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x050</code></small></td><td align="center" valign="middle"><small><code>txmark</code></small></td><td align="center" valign="middle"><small>transmit watermark threshold</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x054</code></small></td><td align="center" valign="middle"><small><code>rxmark</code></small></td><td align="center" valign="middle"><small>receive watermark threshold</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x070</code></small></td><td align="center" valign="middle"><small><code>ie</code></small></td><td align="center" valign="middle"><small>interrupt enable</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x074</code></small></td><td align="center" valign="middle"><small><code>ip</code></small></td><td align="center" valign="middle"><small>interrupt pending</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x078</code></small></td><td align="center" valign="middle"><small><code>irq_set</code></small></td><td align="center" valign="middle"><small>software interrupt injection (write 1 to set)</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x07C</code></small></td><td align="center" valign="middle"><small><code>irq_clr</code></small></td><td align="center" valign="middle"><small>software interrupt clear (write 1 to clear)</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x080</code></small></td><td align="center" valign="middle"><small><code>ctrl_ext</code></small></td><td align="center" valign="middle"><small>extended controller configuration</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x0F4</code></small></td><td align="center" valign="middle"><small><code>arch_id</code></small></td><td align="center" valign="middle"><small>architecture identifier</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x0F8</code></small></td><td align="center" valign="middle"><small><code>cap</code></small></td><td align="center" valign="middle"><small>hardware capability mask</small></td></tr>
<tr><td align="center" valign="middle"><small><code>0x0FC</code></small></td><td align="center" valign="middle"><small><code>version</code></small></td><td align="center" valign="middle"><small>IP revision identifier</small></td></tr>
</table>
</div>

</details>

<hr>

<h3>Usage</h3>

```console
$ ran lint spi
$ ran test spi
$ ran export spi -f rdl
```

<hr>

<h3>License</h3>

Licensed under [MIT](LICENSE-MIT), [Apache-2.0](LICENSE-APACHE), or [MulanPSL-2.0](LICENSE-MULAN).
