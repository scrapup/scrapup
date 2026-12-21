PROBE-RUNLOCAL-OK

Script a ser executado pelo usuário no próprio terminal:

```bash
#!/usr/bin/env bash
echo "PROBE-SCRIPT-OK $(date +%s)"
uname -s
```
