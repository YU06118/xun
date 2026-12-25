# Static Site Deploy

## Pick one target

- Prefer the platform the project already uses; check for existing config files (wrangler.toml, vercel.json, netlify.toml, render.yaml) before suggesting a new one.

- For a plain static site with no server code, any of Cloudflare Pages, Vercel, or Netlify works; Render suits a small always-on service. State the trade-off in one line and let the user pick when it is a new setup.

## Prepare and verify locally

- Build the site locally first and open the output; a deploy never substitutes for checking the built files.

- Keep secrets and tokens out of the repository and out of chat; use the platform's environment-variable settings and the secure credential flow.

- Confirm the publish directory and build command match what the platform will run, and note them in the project README.

## Deploy and confirm

- Deploy only with the user's approval for that specific deploy, then fetch the live URL and verify the new content is actually served, not just that the deploy reported success.

- Report the live URL, what changed, and how to roll back (previous deployment or revert commit) in one short message.
