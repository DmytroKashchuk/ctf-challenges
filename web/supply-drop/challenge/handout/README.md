# my-app

A tiny Node.js app. It has exactly one dependency, `axios`, and it only ever
calls `require('axios')`.

Our builds pull packages from an internal npm mirror instead of the public
registry; its address is the connection info on the challenge page. Use it like
any registry:

```bash
npm install --registry <connection info URL>
npm start
```

Lately, installs from the mirror have been... chatty. Find out why.

**Safety:** install in a throwaway directory, ideally inside a container or VM.
Nothing on this registry is actually dangerous, but installing packages runs
code from strangers, and treating it that way is the whole point.
