# Murmure

Dictée vocale pour Mac, gratuite et sans limite. Tu maintiens une touche, tu
parles, le texte s'écrit là où se trouve ton curseur, dans n'importe quelle appli.

La transcription est faite sur le Mac par [Whisper](https://github.com/ggml-org/whisper.cpp).
Le micro n'est ouvert que pendant la dictée. Ni la voix ni le texte ne sont conservés :
l'audio reste en mémoire vive le temps d'être transcrit, sans historique. Internet ne sert qu'à l'installation
et au téléchargement du modèle, au premier lancement (574 Mo sur puce Apple).

## Installer

Il faut macOS 13.3 ou plus récent.

```bash
./install.sh
```

Au premier lancement, macOS demande deux autorisations :

- **Micro**, pour t'entendre ;
- **Accessibilité**, pour détecter la touche et coller le texte.

L'accessibilité est à redonner après chaque réinstallation.

## Utiliser

| Geste | Effet |
| --- | --- |
| Maintenir Ctrl + Windows, parler, relâcher | Écrit le texte |
| Appui bref sur Ctrl + Windows | Allume la dictée ; un autre appui bref l'éteint et écrit le texte (10 min max) |
| Échap | Annule |

Sur un clavier Mac, Ctrl + Windows correspond à ⌃⌘.

L'icône dans la barre des menus donne accès au reste : touche (Ctrl + Windows,
⌘ droite, Alt Gr, fn), langue, modèle, vocabulaire personnel, suppression des « euh » et
lancement automatique.

Avec la touche fn, règle d'abord Réglages Système > Clavier > « Appuyer sur la
touche 🌐 pour » sur « Ne rien faire ».

## Désinstaller

Quitte Murmure, puis supprime `Murmure.app` et le dossier
`~/Library/Application Support/Murmure`.
