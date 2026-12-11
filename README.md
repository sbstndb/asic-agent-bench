# ASIC Agent Bench

<img src="assets/logo.png" width="120" alt="Logo ASIC Agent Bench">

Benchmark d'agents pour le développement RTL et ASIC. Harbor orchestre Claude Code,
Codex, Pi et OpenCode. OpenRouter sert de fournisseur pour les comparaisons entre
Pi et OpenCode.

Le fichier [specs.md](specs.md) définit les exigences du projet et le catalogue des tâches. [Catalogue en ligne](https://sbstndb.github.io/asic-agent-bench/docs/).

## Validation locale

Sur Linux x86-64 avec Docker, Python et uv, exécuter `make image smoke` pour tester
les cas sentinelles et `make tools` pour installer la révision Harbor utilisée.
Le smoke test exécute la solution de référence et le grader sans appeler de modèle.

| Tâche | Format | Objectif |
|---|---|---|
| `signed-add` | RTL | Corriger l'extension de signe d'un additionneur |
| `axis-last` | RTL | Préserver le dernier octet d'un paquet sous backpressure |
| `yosys-top` | EDA | Produire la netlist du bon module |
| `modulo-seven` | RTL | Corriger un compteur activable modulo 7 |
| `stall-register` | RTL | Stabiliser un registre ready/valid sous blocage |
| `report-completeness` | EDA | Refuser un rapport physique incomplet ou invalide |
| `report-units` | EDA | Normaliser les unités d'un rapport OpenROAD |
| `fifo-async` | RTL/CDC | Transférer un flux entre deux horloges indépendantes |
| `fifo-sync` | RTL | Corriger le retour des pointeurs à profondeur non puissance de deux |
| `axi-write-downsize` | RTL/AXI | Convertir des rafales d’écriture 64 → 32 bits |
| `axis-downsize` | RTL | Convertir AXI-Stream 64 → 32 bits sous backpressure |
| `tensorcore-4x4x4` | ASIC | Concevoir et router un GEMM INT8/FP8 à mode par tuile |
| `tensorcore-2x2x2` | ASIC | Concevoir et router un GEMM signé sur ASAP7 |
| `sdc-generated-clock` | Timing/SKY130 | Rétablir l’analyse d’un chemin vers une horloge générée |
| `tcm-banked` | ASIC RTL | Arbitrer deux maîtres sur quatre banques SRAM |
| `posteda-adder-area` | ASIC | Optimiser un additionneur issu de PostEDA-Bench avec preuve SAT |
| `ppa-gcd` | ASIC | Optimiser la surface post-routage du GCD sur ASAP7 |

Les [fiches GitHub Pages](https://sbstndb.github.io/asic-agent-bench/docs/#catalogue)
sont la source des énoncés. La VM reçoit uniquement la section publique de
l’énoncé, transformée en fichier d’instructions Harbor lors de la préparation
du run. Pour un oracle Harbor local, générer d'abord ce fichier avec
`python3 scripts/materialize-task.py NOM_DE_TÂCHE`.
Les contextes Docker des tâches contiennent exclusivement les fichiers de départ.
Pour les campagnes mesurées, le design est évalué après la session agent. Les
seuils, tests cachés et solutions doivent être injectés côté grader.

## Suite prévue

- Micro-exercices RTL, vérification et scripting.
- FIFO synchrone et CDC, AXI-Stream, AXI mémoire, SRAM ECC et TCM multibanque.
- Tensor core 2×2×2 INT8 puis 4×4×4 INT8/FP8 sur ASAP7.
- Optimisation PPA sous budgets de temps réel et de CPU cumulé.
- Courbes construites à partir des checkpoints validés, avec statut final,
  coût fournisseur, tokens, requêtes modèle et actions quand disponibles.

## Sources

Le suivi des trajectoires s'inspire de **IC-Atlas: Benchmarking AI Agents for
Chip Design from Specifications to Physical Layout**, Qingyao Yang, Tianrun
Gou, Wendong Xu, Chenchen Ding, Liang Chen, Kuan Li et Ngai Wong, arXiv
2612.04375. Les tâches sentinelles sont originales.

- [IC-Atlas](https://arxiv.org/abs/2612.04375)
- [Harbor](https://github.com/harbor-framework/harbor)
- [OpenROAD Flow Scripts](https://github.com/The-OpenROAD-Project/OpenROAD-flow-scripts)
- [PostEDA-Bench](https://github.com/pengjas/posteda-bench)
- [PULP common_cells](https://github.com/pulp-platform/common_cells)
- [PULP AXI](https://github.com/pulp-platform/axi)
- [OpenTitan](https://github.com/lowRISC/opentitan)

## Exécution dans une VM

`scripts/vm-run.sh BASE.qcow2 TASK HARNESS MODEL OUTPUT` démarre une VM x86-64
à partir d'un disque de base Ubuntu compatible cloud-init et SSH. Il faut
préinstaller Docker avec Compose et Buildx, Harbor (`make tools`) et les images
(`make image physical-image`) dans le disque de base. Harbor doit être accessible
au compte `bench`, via un chemin système. La VM utilise un overlay jetable et
une clé SSH temporaire. Par défaut, elle reçoit 16 Gio et quatre vCPU.
`BENCH_RAM_MIB`, `BENCH_VCPUS`, `BENCH_ACCEL` et `BENCH_SSH_PORT` permettent de
régler la machine. `BENCH_ENV_FILE` accepte un fichier de credentials dédiés.

Le runner envoie une copie de la tâche sans tests officiels ni solution. Le zéro
du test technique envoyé à Harbor n'est pas le verdict officiel. La collecte
des livrables utilise les artefacts Harbor. Pour noter un workspace exporté,
utiliser `python3 scripts/grade.py TASK WORKSPACE OUTPUT` sur un contrôleur de
confiance. Ce grader relance les outils dans un conteneur neuf sans accès
réseau et écrit son résultat dans `OUTPUT`. Le runner exporte également les
traces Harbor et les compteurs VM de fin de run.

Le tensor core 2×2×2 utilise une image ORFS x86-64 figée par digest.
`make physical-image` prépare sa VM ou le poste de validation.

`scripts/trajectory.py CHECKPOINTS.jsonl --direction min` produit le CSV de la
trajectoire de surface. Une ligne JSONL contient `checkpoint`, `wall_seconds`,
`cpu_seconds`, `qualified` et, pour un checkpoint validé, `quality`. Les
colonnes `best` et `best_checkpoint` conservent le meilleur résultat valide
atteint à ce budget. Le runner tente une capture toutes les 30 secondes par défaut. Régler
`BENCH_CHECKPOINT_INTERVAL` pour adapter la cadence ou choisir zéro pour désactiver la capture périodique. Rejouer les captures après le run avec
`python3 scripts/replay.py TASK RUN/checkpoints REPLAY_OUTPUT`. L'option
`--physical-metric KEY` lit la métrique dans le rapport physique du grader.
Le temps CPU des checkpoints correspond au compteur cumulé de l'invité depuis
le démarrage de la capture.

Pour générer le disque de base à partir de l'image Ubuntu 24.04 Cloud amd64,
exécuter `scripts/vm-run.sh --prepare UBUNTU-CLOUD.qcow2 OUTPUT`. Le résultat
attendu est `OUTPUT/base.qcow2`. La recette installe Harbor et préconstruit
les images dans la VM. L'hôte doit fournir QEMU x86-64, qemu-img, xorriso,
SSH et l'accès KVM, ou utiliser `BENCH_ACCEL=tcg` pour l'émulation.

`python3 scripts/metrics.py TRIAL --grade GRADE_OUTPUT --checkpoints REPLAY_OUTPUT/checkpoints.jsonl`
résume la durée, la télémétrie Harbor et le verdict indépendant. Les valeurs
absentes de la trace restent indéterminées. Le coût affiché est celui rapporté
par Harbor. La durée du grader indépendant est mesurée séparément. Les étapes agent, requêtes modèle et appels d’outils ont des
compteurs distincts.

Pour le cas PPA, `BENCH_CPU_SECONDS` permet d'arrêter la session quand le
compteur CPU du processus QEMU atteint le budget configuré. Le contrôle
s'effectue à intervalles d'une seconde. La fermeture de Harbor et des conteneurs peut consommer du CPU après le déclenchement de l'arrêt. Activer les checkpoints pour conserver
les candidats soumis avant l'arrêt. En mode `oracle`, le runner injecte la
solution publique pour valider l'infrastructure sans appeler de modèle.
`BENCH_GRADE_TESTS` permet d'enchaîner la notation indépendante avec des tests
conservés sur l'hôte.

Si la préparation a été interrompue, `scripts/vm-run.sh --resume-prepare OUTPUT`
reprend sur le disque de préparation existant. Ce mode concerne uniquement
l'image de base en cours de construction. Les runs utilisent toujours un
overlay neuf.

## Campagnes

`python3 scripts/campaign.py CONFIG BASE.qcow2 OUTPUT --dry-run` affiche la
matrice des tâches et profils. Sans l'option, le runner exécute la matrice en
série et écrit un enregistrement par run dans `OUTPUT/runs.jsonl`.
[configs/oracle.toml](configs/oracle.toml) fournit un exemple sans modèle.

Chaque profil modèle définit `name`, `harness`, `model`, `version` et,
si besoin, `credentials_file`. Ce dernier pointe vers un fichier dédié
situé hors du dépôt. Le bloc `[campaign]` accepte `repeats`, `ram_mib`,
`vcpus`, `eda_threads`, `checkpoint_seconds`, `cpu_seconds` et `grader_root`.
`eda_threads` (ou `BENCH_EDA_THREADS` avec le runner direct) renseigne le nombre
de threads proposé au harness et utilisé par les scripts de flow qui lisent
cette variable. Les rejeux officiels conservent leurs paramètres fixes.
Le dossier
`grader_root` contient un sous-dossier par tâche avec son `test.sh`.

`python3 scripts/export-campaign.py OUTPUT --name "Campagne ASIC"` produit
un JSON relisible avant publication sur Pages. Il sélectionne les métriques
publiables et omet les runs oracle par défaut. Les traces brutes restent
dans le dossier local de campagne.

`make smoke-physical` vérifie les cas avec l’image physique déjà construite.
Le test exécute chaque grader sur l’état initial puis sur la solution de
référence, avec le réseau désactivé.

[configs/model-matrix.example.toml](configs/model-matrix.example.toml) montre
la matrice des quatre harness avec des versions de CLI fixées. Le même ID
OpenRouter dans les profils Pi et OpenCode permet une comparaison à fournisseur
commun. Les fichiers d’identifiants se trouvent hors des tâches et du dépôt.

## Audit local des tentatives

Chaque run conserve le workspace remis, les traces et sorties Harbor
disponibles, les logs de console et le verdict indépendant. Les checkpoints
périodiques gardent les versions distinctes observées. Dans la VM,
`bench-submit "nom du candidat"` capture la version courante sur demande.
Le workspace final demeure la soumission officielle. Le collecteur copie aussi les propositions nommées qu’il observe dans `checkpoints/proposals/`. Ces copies restent disponibles si l’agent modifie ou retire ensuite sa propre copie.

L’index local `RUN/audit/index.json` relie les checkpoints et propositions
explicites à leurs fichiers, signatures SHA-256 et résultats indépendants
disponibles. Il référence aussi les logs bruts, la version du contrôleur et
les empreintes des fichiers envoyés à l’agent. Pour extraire une version
avant un diff ou un rejeu, utiliser
`python3 scripts/audit.py RUN --extract IDENTIFIANT DEST`.

L’audit reste manuel. Une capture périodique peut manquer un état transitoire
et une proposition explicite doit subsister jusqu’à la collecte. Les
empreintes facilitent les contrôles d’intégrité après collecte. Les traces
complètes restent locales et peuvent contenir du contenu fourni par l’agent.
Le rejeu couvre les captures périodiques et les propositions explicites
observées. Une empreinte identique réutilise le résultat du même rejeu.
