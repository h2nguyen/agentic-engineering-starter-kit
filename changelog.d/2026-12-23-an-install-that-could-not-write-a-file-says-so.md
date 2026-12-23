# An install that could not write a file says so

## Fixed

- The installer ends with an error at the first file it cannot write, and names the files it had created up to then. It used to go on, list the failed file as installed and end with exit status 0, which an agent reads as a complete install. A file it wrote only halfway is taken away again: a second run would have kept the half as yours. Where that happened to the block in your own `.gitattributes`, it says to take the block out. A `.gitattributes` of yours that is read-only stops the run before the first file.
- A symbolic link whose target is missing counts as a file that is there. It is kept and reported, and nothing is written through it.
