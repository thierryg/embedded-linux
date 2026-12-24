# labd

Small HTTP daemon that shows the state of the board on port 8080.

`labd.mk` and `Config.in` describe the package; `src/` contains the program. It runs as the user `labd` and reads `/etc/labd.conf` again on `SIGHUP`.

Build again after a change, from `labs/11-buildroot`:

```sh
./build.sh arm64 labd-rebuild all
```
