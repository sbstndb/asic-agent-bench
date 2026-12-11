# GitHub Pages

Le site est servi par GitHub Pages à partir de la branche main.

Pour prévisualiser le rendu, lancer depuis la racine du dépôt :

~~~sh
python3 -m http.server 8000 --directory docs
~~~

## Publier une campagne

Ajouter les résultats à la liste campaigns de results.json. Chaque campagne
a un nom, des runs et, si disponibles, un lien vers les données détaillées.

| Champ | Valeur |
|---|---|
| name | Nom de campagne, avec version ou date si utile |
| source | Lien facultatif vers les données publiables et la révision |
| runs[].task | Identifiant du cas-test |
| runs[].harness | Harness et, si disponible, sa version |
| runs[].model | Identifiant du modèle |
| runs[].verdict | Verdict du grader |
| runs[].wall_seconds | Durée réelle en secondes |
| runs[].cpu_seconds | Temps CPU mesuré en secondes |
| runs[].cost_usd | Coût mesuré en USD |
| runs[].turns | Nombre de tours selon le compteur collecté |

Omettre toute mesure indisponible ou utiliser null. Publier les trajectoires,
les tokens et les détails de provenance dans les données liées de la campagne.
Conserver uniquement les données destinées à être publiques dans ce dossier.

Le dépôt est actuellement publié depuis la branche `main` à la racine.
L'adresse `/asic-agent-bench/docs/` sert le catalogue et l'index racine le
redirige vers cette adresse. Le workflow personnalisé reste déclenchable
manuellement si la source Pages passe à GitHub Actions.

Les courbes s’affichent lorsque les runs exportés contiennent des checkpoints.
Dans une configuration de campagne, activer `replay_checkpoints = true`
et fournir le dossier du grader indépendant avec `grader_root`. Exemple de
mesure physique à minimiser :

~~~toml
[physical_metrics.ppa-gcd]
key = "finish__design__instance__area__stdcell"
label = "Surface des cellules (µm²)"
direction = "min"
~~~

L’export reprend les points évalués et affiche la meilleure valeur validée
en fonction du temps réel ou du CPU cumulé. La série réelle reste distincte
de la série du meilleur résultat cumulé.
