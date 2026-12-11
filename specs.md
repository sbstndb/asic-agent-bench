# Spécifications d’ASIC Agent Bench

## Objectif

Construire un benchmark GitHub de développement agentique en chip design.
Évaluer des modèles sur la conception RTL Verilog/SystemVerilog, la
vérification, le débogage, le scripting EDA, l’intégration ASIC et l’optimisation
physique. Chaque agent reçoit un énoncé et un état de départ, explore le dépôt,
utilise l’environnement et livre un résultat que le grader peut vérifier.

Combiner des tâches originales commencées depuis une spécification et des
tâches issues de dépôts publics à des révisions fixées. Affiner les énoncés et
les niveaux progressivement. Utiliser des solutions de référence et des
travaux humains existants pour calibrer les exercices quand ils correspondent
au contrat, sans recruter de baselines humaines supplémentaires.

## VM et outils

- Exécuter chaque run dans une VM Linux **x86-64**. Le harness et l’agent ont
  les droits nécessaires dans l’invité, notamment pour utiliser le terminal et
  installer des outils.
- Préinstaller dans une image de base reproductible les simulateurs RTL,
  **Yosys, OpenROAD et ASAP7**. ASAP7 est la première cible physique. Prévoir
  aussi **SKY130** pour des tâches et références adaptées.
- Repartir d’un disque d’écriture neuf à chaque run. Éliminer fichiers de
  travail, sessions, caches, paquets et logs du run précédent. Conserver les
  traces côté contrôleur pour l’analyse.
- Rendre configurables la RAM, les vCPU et les threads EDA. Tenir compte du
  plafond actuel d’environ **22 Go** sur la machine. Le profil de départ
  envisagé utilise 16 Gio dans la VM et un run à la fois.
- Consigner les versions du système, des outils, des bibliothèques et du PDK.
  Fixer les paramètres de référence nécessaires aux comparaisons physiques.

## Harness

Utiliser **Harbor** pour orchestrer les tâches. Intégrer et documenter les
quatre harness suivants, avec leurs réglages de modèle, d’authentification,
de permissions et de traces.

| Harness | Accès modèle prévu |
|---|---|
| Claude Code | Claude via Anthropic |
| Codex CLI | Modèles OpenAI |
| OpenCode | OpenRouter |
| Pi | OpenRouter ou fournisseur configuré |

Le couple harness–modèle est l’unité de comparaison. Enregistrer la version
du CLI, le modèle, le fournisseur et les paramètres disponibles. Comparer
deux harness avec le même modèle et fournisseur quand c’est possible.
L’exécution ne requiert aucune intervention humaine pendant le run.

## Catalogue

Prévoir des exercices **très faciles, faciles, moyens, difficiles et
très difficiles**. Calibrer les niveaux après les premiers runs. Maintenir
une collection de micro-exercices pour comparer la durée, le coût et le
nombre de tours sur des correctifs simples.

| Famille | Tâches prévues ou candidates |
|---|---|
| Micro-exercices RTL | Extension de signe, compteur modulo, stabilité ready/valid, retour des pointeurs de FIFO |
| Micro-exercices de vérification | Overflow signé, dernier octet AXI-Stream, reset en cours de transaction, assertion FIFO |
| Micro-exercices d’outillage | Top Yosys, ordre des sources, rapport OpenROAD en JSON, CI avec rapport incomplet |
| Composants de transport | FIFO synchrone et asynchrone, convertisseur AXI-Stream avec TKEEP et TLAST, pont AXI avec bursts et transactions en vol |
| Composants mémoire | TCM ou scratchpad à plusieurs banques avec conflits et arbitrage, SRAM avec ECC et scrubbing |
| Flow ASIC | Diagnostic de synthèse, réparation SDC, collecte des métriques et comparaison de runs |
| Optimisation | Exploration PPA sous budget à partir d’un design existant. L’agent choisit quand exploiter une étape rapide et quand lancer un routage complet. |

### Tensor cores

- **2×2×2 sur ASAP7** comme exercice de référence du flow complet. Partir d’un
  dépôt quasi vide. Livrer le RTL, la vérification et les scripts de synthèse et
  placement-routage. Le contrat de départ fixe les entrées INT8 signées, les
  accumulateurs INT32, l’ordre d’empaquetage, le reset et le protocole ready/valid.
- **4×4×4** comme variante difficile. Explorer d’abord **INT8 et FP8 E4M3**,
  avec un mode par tuile, des transactions qui se chevauchent et du
  backpressure. Définir l’accumulation et l’arrondi du flottant. Calibrer le
  débit et la surface sur une baseline mesurée.
- **Variantes possibles** : ajouter INT16 et FP16, augmenter le nombre de
  transactions en vol, réduire la bande passante d’entrée ou imposer une
  optimisation de surface à débit et timing fixés.

## Publication des cas-tests

Les fiches canoniques sont publiées sur GitHub Pages. Chaque fiche présente le
problème, les contraintes d’ingénierie, les métriques et leur méthode de
collecte. Les schémas techniques représentent les signaux, les champs ou les étapes de mesure. Les courbes sont réservées aux trajectoires de résultats mesurées.
L’instruction Harbor est générée depuis la partie publique de la fiche.

## Validation indépendante

L’agent reçoit le contrat du design, les contraintes d’ingénierie et les
livrables. Il construit ses vérifications et peut utiliser les rapports des
outils. **Les critères de notation, tests officiels, assertions, vecteurs et
seuils restent hors de l’environnement et de l’énoncé de l’agent.**

Le grader évalue les sources et artefacts remis depuis un état indépendant
après la session. Recalculer les mesures physiques avec la plateforme, la
configuration de référence et les contraintes de la tâche. Pour une
optimisation, établir la correction fonctionnelle et la validité physique
avant de qualifier un gain. Pour une tâche de vérification, exécuter le test
livré sur la version correcte et sur les versions défectueuses prévues.

Publier les tâches et sources réutilisables sur GitHub en privilégiant les
projets publics. Les tests de développement et les références publiques
servent au rejeu public. Les critères utilisés pour une campagne à l’aveugle
restent côté grader, hors de portée des agents pendant leurs sessions.

## Budgets, traces et trajectoires

- Commencer avec des **budgets de temps réel généreux**, configurables par
  tâche. Prévoir aussi un plafond de CPU cumulé pour certains cas, notamment
  le sweep PPA. Les builds interrompus consomment le budget. Le coût du
  grader est mesuré séparément.
- Consigner le verdict final, la durée totale et le temps jusqu’au premier
  checkpoint validé. Collecter quand disponibles le coût fournisseur, les
  tokens d’entrée, de sortie et de cache, les requêtes modèle, le compteur
  natif de tours, les appels d’outils et les lancements de flows EDA. Identifier
  les coûts estimés et les données indisponibles.
- Sur les tâches sélectionnées, capturer plusieurs versions du design. Le
  grader les rejoue après la session. Afficher **la trajectoire complète
  évaluée**, les checkpoints invalides, le meilleur résultat valide au fil du
  budget et le résultat final.
- Utiliser le temps réel et, lorsque pertinent, le **CPU cumulé** pour les
  courbes. Rejouer davantage de checkpoints sur les petits cas et fixer une
  cadence commune de rejeu sur les flows plus coûteux.
- Pour le sweep PPA, comparer à budget commun et tracer le nombre et la
  durée des routages complets. Laisser l’agent allouer son budget entre
  diagnostics, exploration et builds complets.

## Audit des tentatives

Conserver côté contrôleur le code final, les propositions explicites et les
versions observées par capture périodique, avec leurs horodatages et empreintes.
Garder les traces du harness, les appels d’outils et leurs retours lorsqu’ils
sont disponibles, les journaux d’exécution et les rapports du grader. Un index
par run doit relier ces éléments pour permettre un examen manuel ou une
nouvelle évaluation. L’export public se limite aux mesures validées pour
publication.

## Attribution et provenance

Citer **Qingyao Yang, Tianrun Gou, Wendong Xu, Chenchen Ding, Liang Chen,
Kuan Li et Ngai Wong**, *IC-Atlas: Benchmarking AI Agents for Chip Design
from Specifications to Physical Layout*, arXiv:2612.04375. Son protocole
inspire la notation indépendante et les courbes de progression. La suite
combine nos cas originaux et des tâches issues de projets publics.

Pour chaque emprunt, documenter le papier associé, le dépôt source, la révision,
la licence et les adaptations. L’origine de chaque tâche et son statut de
validation doivent être traçables.

- [IC-Atlas](https://arxiv.org/abs/2612.04375)
- [Harbor](https://github.com/harbor-framework/harbor)
- [OpenROAD Flow Scripts](https://github.com/The-OpenROAD-Project/OpenROAD-flow-scripts)
- [PostEDA-Bench](https://github.com/pengjas/posteda-bench)
- [CVDP](https://github.com/NVlabs/cvdp_benchmark)
- [PULP common_cells](https://github.com/pulp-platform/common_cells)
- [PULP AXI](https://github.com/pulp-platform/axi)
- [OpenTitan](https://github.com/lowRISC/opentitan)
