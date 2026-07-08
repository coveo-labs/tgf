package main

import (
	"fmt"
	"os"
	"runtime"
	"time"

	"github.com/blang/semver/v4"
)

const locallyBuilt = "(Locally Built)"
const autoUpdateFile = "TGFAutoUpdate"

//go:generate moq -out runner_updater_moq_test.go . RunnerUpdater

// RunnerUpdater allows flexibility for testing
type RunnerUpdater interface {
	GetUpdateVersion() (string, error)
	GetDownloadURL(version string) string
	GetLastRefresh(file string) time.Duration
	SetLastRefresh(file string)
	ShouldUpdate() bool
	DoUpdate(url string) (err error)
	Run() int
	Restart() int
}

// RunWithUpdateCheck checks if an update is due, checks if current version is outdated and performs update if needed
func RunWithUpdateCheck(c RunnerUpdater) int {
	if !c.ShouldUpdate() {
		return c.Run()
	}

	log.Debug("Comparing local and latest versions...")
	c.SetLastRefresh(autoUpdateFile)
	updateVersion, err := c.GetUpdateVersion()
	if err != nil {
		log.Errorln("Error fetching update version:", err)
		return c.Run()
	}
	latestVersion, err := semver.Make(updateVersion)
	if err != nil {
		log.Errorf(`Semver error on retrieved version "%s" : %v`, updateVersion, err)
		return c.Run()
	}

	currentVersion, err := semver.Make(version)
	if err != nil {
		log.Warningf(`Semver error on current version "%s": %v`, version, err)
		return c.Run()
	}

	if currentVersion.GTE(latestVersion) {
		log.Debugf("Your current version (%v) is up to date.", currentVersion)
		return c.Run()
	}

	url := c.GetDownloadURL(latestVersion.String())

	executablePath, err := os.Executable()
	if err != nil {
		log.Errorln("Executable path error:", err)
	}

	log.Warningf("Updating %s from %s ==> %v", executablePath, version, latestVersion)
	if err := c.DoUpdate(url); err != nil {
		log.Errorf("Failed update for %s: %v", url, err)
		return c.Run()
	}

	log.Infoln("TGF updated to", latestVersion)
	log.Warning("TGF is restarting...")
	return c.Restart()
}

// PlatformZipPath returns the JFrog Artifactory repo path for the given version's zip artifact.
// This path is used with "jf rt dl" which handles the server URL internally.
func PlatformZipPath(version, repo string) string {
	name := runtime.GOOS
	if name == "darwin" {
		name = "macOS"
	}
	arch := runtime.GOARCH
	if arch == "amd64" {
		arch = "64-bits"
	}
	return fmt.Sprintf("%s/tgf/%s/tgf_%[2]s_%s_%s.zip", repo, version, name, arch)
}
