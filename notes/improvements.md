# Future work

- `REG_OUT = 1`: the critical path is now `PWDATA` → error check → register enable. The error is already stored in a flip-flop at the end of SETUP; using that bit to gate the write would shorten this path. The comparators stay on it (they still feed the error flip-flop); only the write-enable logic after them moves to the next cycle.
- Mutation script like the one in `digital-p2-uart-fifo-ip`.
- Shadow registers for PERIOD / DUTY, updated at rollover.
