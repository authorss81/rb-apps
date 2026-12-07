# tar

> Utilitaire d'archivage.
> Souvent combine avec une methode de compression.

- Creer une archive a partir de fichiers :
  `tar cf {{cible.tar}} {{chemin/vers/fichier1}} {{chemin/vers/fichier2}}`

- Extraire une archive :
  `tar xf {{source.tar}}`

- Creer une archive gzip depuis un dossier :
  `tar czf {{cible.tar.gz}} {{chemin/vers/dossier}}`

- Lister le contenu d'une archive :
  `tar tf {{source.tar}}`
