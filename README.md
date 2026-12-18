# linux-wifi-hotspot

Turn a USB Wi-Fi adapter into a hotspot that shares your Wi-Fi, with NetworkManager.

wlan0 = internet, wlan1 = hotspot. Also allows the traffic through Docker's DOCKER-USER chain.

## Use
Set `SSID` and `PASSWORD` at the top, connect wlan0 to Wi-Fi, then:
```
./hotspot.sh
```
