# tar

> Archiving utility.
> Often combined with a compression method.

- Create an archive from files:
  `tar cf {{target.tar}} {{path/to/file1}} {{path/to/file2}}`

- Extract an archive:
  `tar xf {{source.tar}}`

- Create a gzipped archive from a directory:
  `tar czf {{target.tar.gz}} {{path/to/directory}}`

- List the contents of an archive:
  `tar tf {{source.tar}}`
