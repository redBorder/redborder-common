%undefine __brp_mangle_shebangs

Name: redborder-common
Version: %{__version}
Release: %{__release}%{?dist}
BuildArch: noarch
Summary: Package for redborder containing common functions and scripts.

License: AGPL 3.0
URL: https://github.com/redBorder/redborder-common
Source0: %{name}-%{version}.tar.gz

Requires: bash figlet util-linux vim mlocate tree htop tmux screen 
Requires: net-tools tcpdump wget bwm-ng btop xmlstarlet iotop
Requires: python3-dnf-plugin-versionlock
Requires: glibc-langpack-en
Requires: httping
Requires: traceroute bind-utils
Requires: govc


%description
%{summary}

%prep
%setup -qn %{name}-%{version}

%build

%install
mkdir -p %{buildroot}/etc/profile.d
mkdir -p %{buildroot}/usr/lib/redborder/bin
mkdir -p %{buildroot}/usr/lib/redborder/scripts
install -D -m 0644 resources/redborder-common.sh %{buildroot}/etc/profile.d
cp resources/bin/* %{buildroot}/usr/lib/redborder/bin
cp -r resources/etc/* %{buildroot}/etc
cp resources/scripts/* %{buildroot}/usr/lib/redborder/scripts
chmod 0755 %{buildroot}/usr/lib/redborder/bin/*
chmod 0755 %{buildroot}/usr/lib/redborder/scripts/*
install -D -m 0644 resources/systemd/rb-root-monitors.service %{buildroot}/usr/lib/systemd/system/rb-root-monitors.service
install -D -m 0644 resources/systemd/rb-root-monitors.timer %{buildroot}/usr/lib/systemd/system/rb-root-monitors.timer

%pre
getent group redborder >/dev/null || groupadd -r redborder
getent passwd redborder >/dev/null || \
    useradd -r -g redborder -d /home/redborder -s /bin/bash \
    -c "User of redborder framework" redborder -m
exit 0

%post
systemctl daemon-reload >/dev/null 2>&1 || :

%preun
# Removal (not upgrade): stop and disable the timer before its unit goes away
if [ $1 -eq 0 ]; then
  systemctl --no-reload disable --now rb-root-monitors.timer >/dev/null 2>&1 || :
fi

%postun
systemctl daemon-reload >/dev/null 2>&1 || :

%files
%defattr(0755,root,root)
/usr/lib/redborder/bin
/usr/lib/redborder/scripts
%defattr(0644,root,root)
/etc/profile.d/redborder-common.sh
/etc/objects/mac_vendors
/usr/lib/systemd/system/rb-root-monitors.service
/usr/lib/systemd/system/rb-root-monitors.timer

%doc

%changelog
* Wed Dec 30 2026 Miguel Negrón <manegron@redborder.com>
- rb_root_monitors.sh: a timeout per command and one reading time per monitor, so a hung BMC does not make cache_hits stale

* Wed Dec 30 2026 Miguel Negrón <manegron@redborder.com>
- systemctl daemon-reload after installing or removing rb-root-monitors.service/.timer, disable the timer on removal

* Tue Dec 29 2026 Miguel Negrón <manegron@redborder.com>
- Add rb_root_monitors.sh and rb-root-monitors.timer (from redborder-manager): the redborder-monitor monitors that need root, on every node

* Thu Nov 26 2026 Miguel Negrón <manegron@redborder.com>
- Add rb_migrate_to_seaweedfs.sh to migrate the S3 service from MinIO to SeaweedFS

* Wed Nov 25 2026 Miguel Negrón <manegron@redborder.com>
- Add rb_migrate_to_cinc.sh to migrate nodes from Chef to Cinc

* Tue May 26 2026 manegron <manegron@redborder.com>
- Add traceroute and bind-utils as dependency

* Tue Feb 3 2026 manegron <manegron@redborder.com>
- Add glibc-langpack-en as dependency

* Mon Aug 4 2025 manegron <manegron@redborder.com>
- Install python3-dnf-plugin-versionlock

* Mon Jul 21 2025 Vicente Mesa <vimesa@redborder.com>
- Add rb_backup_chef

* Mon Sep 16 2024 Miguel Negrón <manegron@redborder.com>
- Add xmlstarlet and iotop

* Mon Jun 03 2024 Miguel Negrón <manegron@redborder.com>
- Add bwm-ng and btop

* Thu May 23 2024 Miguel Negrón <manegron@redborder.com>
- Add wget

* Fri May 17 2024 Miguel Negrón <manegron@redborder.com>
- Add tree htop tmux screen net-tools tcpdump 

* Mon May 13 2024 Miguel Negrón <manegron@redborder.com>
- Add vim and mlocate as require 

* Wed Nov 15 2023 Miguel Álvarez <malvarez@redborder.com> - 1.0.2-1
- Added mac vendors file

* Fri Apr 21 2023 Vicente Mesa <vimesa@redborder.com> - 1.0.1-1
- Added scripts folder

* Wed Oct 26 2016 Juan J. Prieto <jjprieto@redborder.com> - 1.0.0-1
- Added wrapper to ruby scripts

* Thu Sep 08 2016 Carlos J. Mateos <cjmateos@redborder.com> - 1.0.0-1
- Remove unused scripts

* Thu Jul 07 2016 Carlos J. Mateos <cjmateos@redborder.com> - 1.0.0-1
- Added various rb scripts

* Thu Jun 23 2016 Juan J. Prieto <jjprieto@redborder.com> - 1.0.0-1
- first spec version
