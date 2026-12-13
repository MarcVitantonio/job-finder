# Job Finder

A small Windows app that searches the job sites of Columbus, Ohio employers (hospitals, healthcare,
insurance, banking) using keyword groups you manage in the app.

## Install

1. Download **[Job-Finder-Setup.zip](https://github.com/MarcVitantonio/job-finder/releases/latest/download/Job-Finder-Setup.zip)**.
2. Right-click it, choose **Extract All**, and open the new folder.
3. Double-click **Install Job Finder**. If Windows asks whether to run it, choose **Run**.

It installs for the current user (no admin rights), adds Desktop and Start menu shortcuts, and opens the app.
Updates install themselves when the app is opened. Remove it from Settings > Apps > Job Finder.

## Publishing an update

Edit the files in `app/`, then:

```powershell
.\publish.ps1 -Note "What changed"
```

To try changes before publishing, run `Run here.cmd` (uses its own settings in `app/`, not committed).

To undo a bad update, put the old files back (`git checkout v1.0.0 -- app`) and publish again.
