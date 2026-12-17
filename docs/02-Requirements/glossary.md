# Glossary

| Term | Definition |
|---|---|
| Acceptance criterion | Verifiable condition that a user story must fulfil to be considered done. |
| APN | Access Point Name – gateway configuration a cellular modem needs to reach the mobile operator's data network. |
| BLE | Bluetooth Low Energy – short-range radio standard optimized for low power consumption; used for the communication between app and station. |
| Build flavor | Variant of the same app built with different configuration values; here a test build (all BLE devices shown) and a release build (METOS devices only). |
| Checksum | Redundant value appended to a data frame that allows the receiver to detect transmission errors. |
| Commissioning | Initial on-site setup of a weather station: verifying sensors, configuring communication parameters and confirming data transmission. |
| Demo mode | App mode in which a simulated METOS 5 station with realistic test data replaces real hardware. |
| FieldClimate | Pessl Instruments' cloud platform that stores, processes and visualizes weather station data and provides a REST API. |
| FOTA | Firmware over the air – remote firmware update of a device; out of scope for this project. |
| GATT | Generic Attribute Profile – BLE data model of services and characteristics used between app (central) and station (peripheral). |
| Integration test | Automated test that runs a complete user flow through all layers of the app, here against the simulated station. |
| Log-distance path-loss model | Propagation model relating signal strength to distance: RSSI = P₁ₘ − 10·n·log₁₀(d), with P₁ₘ the reference power at 1 m and n the environment factor (≈ 2 in free space, higher with obstacles). |
| LoRa / LoRaWAN | Long-range, low-power radio technology and network protocol used by METOS stations as an alternative to cellular transmission. |
| Measured power (P₁ₘ) | Calibrated RSSI value at a distance of 1 m from the transmitter; reference point for the distance estimation. |
| METOS 5 | Current flagship weather station of Pessl Instruments (STM32L476-based) with an experimental BLE module (Quectel HCM511S). |
| MoSCoW | Prioritization scheme: Must, Should, Could, Won't have. |
| MTU | Maximum Transmission Unit – largest payload per BLE packet; negotiated at connection time and decisive for transfer speed. |
| RSSI | Received Signal Strength Indicator – power of a received radio signal in dBm (e.g. −60 dBm strong, −90 dBm weak). |
| Store-and-forward | Pattern in which data is stored locally on the phone and sent to the server later, once connectivity is available. |
| Technical debt | Consciously accepted shortcuts or open non-functional gaps, documented for later resolution. |
| User story | Requirement written from the user's perspective: "As a <role>, I want <goal>, so that <benefit>". |
| Widget test | Automated Flutter test of a single screen or UI element without a real device. |
| WIP limit | Work-in-progress limit – Kanban rule that restricts the number of cards in a column. |
| Work package | Self-contained unit of work with an effort estimate, used for planning and progress tracking. |
