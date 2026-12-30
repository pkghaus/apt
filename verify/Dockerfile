# One image for every suite. debrebuild's mmdebstrap builder makes the build
# environment from the record alone, so this only has to run the tools. Stable,
# because a sid image fails to build whenever sid is mid-transition.
FROM debian:trixie

# snapshot.debian.org is a rate-limited volunteer service, and apt's default
# Acquire::Retries is 0: one refused fetch out of several hundred would fail
# the whole rebuild and leave the verdict UNKWN with nothing learned.
RUN printf 'Acquire::Retries "5";\n' > /etc/apt/apt.conf.d/80-pkghaus-retries
RUN apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
      devscripts mmdebstrap libstring-shellquote-perl libfile-homedir-perl \
      python3-requests python3-debian python3-apt apt-utils ca-certificates curl equivs dpkg-dev \
      build-essential sbuild uidmap gpgv debian-archive-keyring >/dev/null

# trixie's devscripts 2.25 crashes in debootsnap on a record naming a version
# only debian-security has (metasnap's 404 says arch "all"); 2.26 handles it.
RUN echo 'deb http://deb.debian.org/debian trixie-backports main' \
      > /etc/apt/sources.list.d/backports.list \
    && apt-get update -qq \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
         -t trixie-backports devscripts >/dev/null \
    && rm /etc/apt/sources.list.d/backports.list

# Three edits to debrebuild's mmdebstrap builder. The first two are bugs, and
# those edits do nothing once the package carries a fix.
#  - mmdebstrap doesn't wait for tar when it filters device nodes out of a
#    tarball, so the build starts in a half-unpacked chroot ("env: Permission
#    denied"). A privileged container can create the nodes: drop the filter.
#  - 2.26.11 passes the number of recorded environment variables to env instead
#    of the variables ("env: '2': No such file or directory"). Fixed by 2.26.18.
#  - It empties the environment. zig finds its cache through HOME, which a
#    .buildinfo doesn't record, so the build gets the one a container has.
RUN sed -i \
      -e '/--skip=tar-in\/mknod/d' \
      -e "s/(map String::ShellQuote::shell_quote, @environment)/(join ' ', map { String::ShellQuote::shell_quote(\$_) } @environment)/" \
      -e "s|'PATH=/usr/sbin:/usr/bin:/sbin:/bin',|& 'HOME=/root',|" \
      /usr/bin/debrebuild \
    && perl -c /usr/bin/debrebuild \
    && ! grep -qE 'tar-in/mknod|\(map String::ShellQuote::shell_quote, @environment' /usr/bin/debrebuild \
    && grep -q "'HOME=/root'," /usr/bin/debrebuild
