# A document's own Related line is left alone

## Fixed

- The typed-link gate no longer fails a document or a decision record whose `**Related:**` line holds only ordinary links, issue numbers or addresses, and no longer reads documents under `node_modules/`. A token on such a line is checked as before, and so is every line in a rule, skill, agent, command or script. For a line that is not the kit's, the message says how to name the files the gate reads.
