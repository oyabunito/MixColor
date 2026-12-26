# Murmure

Dictée vocale pour Mac, gratuite et sans limite. Tu maintiens une touche, tu
parles, le texte s'écrit là où se trouve ton curseur, dans n'importe quelle appli.

La transcription est faite sur le Mac par [Whisper](https://github.com/ggml-org/whisper.cpp).
La voix n'est jamais envoyée ni enregistrée ; Internet ne sert qu'à l'installation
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
| Maintenir ⌘ droite, parler, relâcher | Écrit le texte |
| Double appui sur ⌘ droite | Mains libres, jusqu'au prochain appui (10 min max) |
| Échap | Annule |

L'icône dans la barre des menus donne accès au reste : touche (⌘ droite, ⌥ droite,
fn), langue, modèle, vocabulaire personnel, suppression des « euh », lancement
automatique et dix dernières dictées.

Avec la touche fn, règle d'abord Réglages Système > Clavier > « Appuyer sur la
touche 🌐 pour » sur « Ne rien faire ».

## Désinstaller

Quitte Murmure, puis supprime `Murmure.app` et le dossier
`~/Library/Application Support/Murmure`.
