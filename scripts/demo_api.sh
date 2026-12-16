#!/usr/bin/env bash
# =====================================================================
# Démonstration de l'API REST pour la soutenance.
# Prérequis : l'API tourne dans un autre terminal (make api).
# Usage     : bash scripts/demo_api.sh          (pause entre les étapes)
#             PAUSE=0 bash scripts/demo_api.sh  (tout d'un coup)
# =====================================================================
set -euo pipefail

A="${API_URL:-http://127.0.0.1:8000/api/v1}"
PAUSE="${PAUSE:-1}"

json()  { python3 -m json.tool --no-ensure-ascii; }
titre() { printf '\n\033[1;36m=== %s ===\033[0m\n' "$1"; }
cmd()   { printf '\033[2m$ %s\033[0m\n' "$1"; }
suite() { [ "$PAUSE" = "1" ] && read -rp $'\n[Entrée pour continuer] ' _ || true; }

jeton() {  # jeton <client_id> <client_secret>
    curl -s -X POST "$A/token" -H "Content-Type: application/json" \
        -d "{\"client_id\":\"$1\",\"client_secret\":\"$2\"}" \
        | python3 -c "import sys, json; print(json.load(sys.stdin)['access_token'])"
}

curl -s -o /dev/null "$A/sante" || { echo "L'API ne répond pas sur $A : lancer « make api » dans un autre terminal."; exit 1; }

titre "1. Sans jeton : accès refusé"
cmd "curl $A/vehicules"
curl -s -o /dev/null -w "HTTP %{http_code}\n" "$A/vehicules"
suite

titre "2. Mauvais secret : authentification refusée"
cmd "curl -X POST $A/token -d '{client_id: tableau-de-bord, client_secret: faux}'"
curl -s -w "\nHTTP %{http_code}\n" -X POST "$A/token" -H "Content-Type: application/json" \
    -d '{"client_id":"tableau-de-bord","client_secret":"faux"}'
suite

titre "3. Obtention d'un jeton (client tableau de bord)"
cmd "curl -X POST $A/token -d '{client_id: tableau-de-bord, client_secret: ***}'"
curl -s -X POST "$A/token" -H "Content-Type: application/json" \
    -d '{"client_id":"tableau-de-bord","client_secret":"dashboard-dev"}' | json
TOKEN=$(jeton tableau-de-bord dashboard-dev)
suite

titre "4. Véhicules (portée flotte:lire)"
cmd "curl $A/vehicules?limite=3 -H 'Authorization: Bearer \$TOKEN'"
curl -s "$A/vehicules?limite=3" -H "Authorization: Bearer $TOKEN" | json
suite

titre "5. Stations"
cmd "curl $A/stations?limite=3 -H 'Authorization: Bearer \$TOKEN'"
curl -s "$A/stations?limite=3" -H "Authorization: Bearer $TOKEN" | json
suite

titre "6. État d'un véhicule, puis véhicule inconnu"
cmd "curl $A/vehicules/VLO-00007/etat"
curl -s "$A/vehicules/VLO-00007/etat" -H "Authorization: Bearer $TOKEN" | json
cmd "curl $A/vehicules/VLO-99999/etat"
curl -s -o /dev/null -w "HTTP %{http_code}\n" "$A/vehicules/VLO-99999/etat" -H "Authorization: Bearer $TOKEN"
suite

titre "7. Jeu consolidé : filtré, paginé (les six sources sur une ligne)"
cmd "curl '$A/flotte/horaire?zone=centre&debut=2026-05-12T08:00:00&limite=2'"
curl -s "$A/flotte/horaire?zone=centre&debut=2026-05-12T08:00:00&limite=2" -H "Authorization: Bearer $TOKEN" | json
suite

titre "8. Portée insuffisante : le tableau de bord ne voit pas les locations"
cmd "curl $A/locations?limite=1 -H 'Authorization: Bearer \$TOKEN'"
curl -s "$A/locations?limite=1" -H "Authorization: Bearer $TOKEN" | json
suite

titre "9. Client analyste (portée locations:lire) : abonné pseudonymisé"
T_ANA=$(jeton analyste analyste-dev)
cmd "curl $A/locations?limite=1 -H 'Authorization: Bearer \$T_ANA'"
curl -s "$A/locations?limite=1" -H "Authorization: Bearer $T_ANA" | json
suite

titre "10. Client supervision (portée exploitation:lire) : qualité des données"
T_SUP=$(jeton supervision supervision-dev)
cmd "curl $A/exploitation/qualite -H 'Authorization: Bearer \$T_SUP'"
curl -s "$A/exploitation/qualite" -H "Authorization: Bearer $T_SUP" | json

titre "Fin de la démonstration"
