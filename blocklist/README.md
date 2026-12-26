# Bangladesh betting and gambling blocklist

Global blocklists miss most of the betting sites advertised to Bangladeshi
users, and they cannot keep up with the mirrors (babu88q.com, krikya11.live,
1xbet-bangladesh.mobi...). This list fixes that with brand patterns that
catch every mirror of a brand, plus exact domains for the rest.

It is free for anyone to use. Our family DNS loads it, and so can your own
AdGuard Home, Pi-hole (regex), NextDNS or Blocky.

- AdGuard Home: Filters → DNS blocklists → Add → paste the raw URL of
  `bd-gambling.txt`.

## Found automatically

Every night a job (`.github/workflows/blocklist-discovery.yml`) opens the
brands' own sites, follows where they send people, and collects the mirror
domains they link to. A domain is added only if it is not blocked yet, is
not one of the top 1 million websites, and its own page reads like a betting
site. They go under "Found automatically", at most 50 a day, straight to
main with no review. Each day is one commit: revert it to undo that day.

## Adding a site

1. Open a pull request that adds one line to `bd-gambling.txt`.
2. A new brand gets a pattern like `/brandname/`. A brand whose name is a
   normal word gets an exact domain like `||brand.com^`.
3. In the pull request, show that the site is betting: a link to its ad, its
   Facebook page or a screenshot.
4. The check runs automatically. It fails if a pattern matches any normal
   site in the top 1 million websites. If it fails, make the pattern stricter.

To report a site without GitHub, use the form on our website.

## Reporting a wrong block

If a normal site is blocked, open an issue with the site's address. Wrong
blocks are fixed first, before anything else.
