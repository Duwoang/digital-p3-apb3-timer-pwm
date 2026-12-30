# Future work

- `REG_OUT = 1`: the critical path is now `PWDATA` → error check → register enable. The error is already stored in a flip-flop at the end of SETUP; using that bit to gate the write would remove the comparators from this path.
- Mutation script like the one in `digital-p2-uart-fifo-ip`.
- Shadow registers for PERIOD / DUTY, updated at rollover.
