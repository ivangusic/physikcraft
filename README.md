# PhysikCraft Q1

Voxel-Lernspiel für den Physik-Leistungskurs Q1 (Elektrisches Feld, Magnetisches Feld, Gravitation).

Spielen: https://ivangusic.github.io/physikcraft/

## e-Labor

`e-labor.html` ist ein digitales Elektrik- und Elektroniklabor mit Steckplatte, Netzgeräten, Multimeter und Sensoren: https://ivangusic.github.io/physikcraft/e-labor.html

### Mac-App

`mac-app/` verpackt `e-labor.html` als eigenständige Mac-App (Intel und Apple Silicon, ohne Internet). Bei jeder Änderung an `e-labor.html` baut GitHub Actions („e-Labor Mac-App“) eine neue Installationsdatei `e-Labor.dmg` und prüft sie. Auf einem Mac mit Xcode-Befehlszeilenwerkzeugen geht das auch mit `mac-app/build.sh`.
