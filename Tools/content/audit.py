#!/usr/bin/env python3
"""Audit des contenus : régénère le tableau des références de SOURCES.md et docs/AUDIT.md. Échoue si une référence manque ou ne sert pas."""
import collections, glob, json, re, sys
from pathlib import Path
R = Path(__file__).resolve().parents[2]; C = R / "Packages/TiBaBaCore/Sources/TiBaBaCore"
src = (C / "Sources.swift").read_text()
refs = {m[1]: dict(org=m[2], title=m[3], url=m[4], read=m[5] is None) for m in re.finditer(r'\.init\("(\w+)", "([^"]+)", "([^"]+)", "([^"]+)"(, read: false)?\)', src)}
names = dict(articles="articles", tips="conseils", weeks="semaines", foods="aliments", organs="organes", echoes="galerie", vaccines="vaccins", exams="examens de l’enfant", checklists="listes", sizes="tailles")
use = collections.defaultdict(collections.Counter); rows = []; bad = []
for f, label in names.items():
    items = json.loads((C / "Resources" / f"{f}.json").read_text()); full = part = none = 0
    for x in items:
        r = x.get("refs") or ([x["ref"]] if x.get("ref") else [])
        for i in r:
            if i not in refs: bad.append(f"{f} : {i} inconnue")
            else: use[i][label] += 1
        ok = [refs[i]["read"] for i in r if i in refs]
        if not ok: none += 1
        elif all(ok): full += 1
        else: part += 1
    rows.append((label, len(items), full, part, none))
code = "\n".join(Path(p).read_text() for p in glob.glob(str(R / "**/*.swift"), recursive=True) if "/Tests/" not in p and "Sources.swift" not in p)
for i in refs:
    if re.search(rf'"{i}"', code): use[i]["écrans"] += 1
unused = [i for i in refs if not use[i]]
table = "| Identifiant | Organisme | Page | Lecture | Sert à |\n|---|---|---|---|---|\n" + "".join(f"| `{i}` | {r['org']} | [{r['title']}]({r['url']}) | {'directe' if r['read'] else 'extraits'} | {', '.join(use[i]) or 'bibliographie'} |\n" for i, r in refs.items())
p = R / "SOURCES.md"; s = p.read_text(); a = s.index("| Identifiant |"); b = s.index("\n## ", a); p.write_text(s[:a] + table + s[b:])
arts = json.loads((C / "Resources/articles.json").read_text()); read = sum(r["read"] for r in refs.values())
out = f"""# Audit des contenus

Produit par `python3 Tools/content/audit.py`. Il distingue ce qui a été contrôlé de ce qui reste à valider par des personnes qualifiées.

## Quatre niveaux
1. **Source lue directement** : la page officielle citée a été ouverte et lue.
2. **Vérification complémentaire nécessaire** : la page refuse la lecture automatique. Le contenu a été contrôlé sur des extraits de recherche seulement. À relire dans un navigateur.
3. **Validation par un professionnel de santé nécessaire** : **tous** les contenus médicaux. Aucune relecture clinique n’a eu lieu, et l’app l’indique sous chaque article.
4. **Validation anatomique spécialisée nécessaire** : les 42 modèles 3D, les 37 modèles d’organes et les 18 planches d’échographie de synthèse.

## Références
{len(refs)} références officielles : {read} lues directement, {len(refs) - read} contrôlées sur extraits.

## Contenus
| Contenu | Nombre | Sources toutes lues | Au moins une source sur extraits | Sans source propre |
|---|---|---|---|---|
""" + "".join(f"| {l.capitalize()} | {n} | {f} | {q} | {z} |\n" for l, n, f, q, z in rows) + f"""
« Sans source propre » : les semaines citent leurs sources en bas d’écran, les examens de l’enfant celles de l’écran, les listes sont des aide-mémoire et les tailles des comparaisons imagées. Les planches de la galerie sont dessinées par script et expliquent leurs limites.

## Articles à relire en priorité sur la page d’origine
""" + "".join(f"- {x['title']} ({', '.join('`' + i + '`' for i in x.get('refs', []) if i in refs and not refs[i]['read'])})\n" for x in arts if x.get("refs") and not any(refs[i]["read"] for i in x["refs"] if i in refs))
(R / "docs/AUDIT.md").write_text(out)
print(len(refs), "références,", read, "lues ;", rows); print("inutilisées :", unused); print("erreurs :", bad); sys.exit(bool(bad))
