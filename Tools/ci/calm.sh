#!/bin/bash
# Un simulateur qui vient de démarrer sature le Mac pendant plusieurs minutes : l’app met alors 15 s à s’ouvrir.
# On attend que la charge redescende, quatre minutes au plus, pour que les essais mesurent l’app et non la machine.
for i in $(seq 24); do
  L=$(sysctl -n vm.loadavg | awk '{gsub(",",".",$2); print int($2)}')
  [ "$L" -lt 15 ] && break; sleep 10
done
echo "Charge du Mac avant les essais : $L ($(( (i - 1) * 10 )) s d’attente)"
