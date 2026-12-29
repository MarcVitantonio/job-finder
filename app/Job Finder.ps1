# Job Finder
# Searches Columbus-area hospital, healthcare, insurance and banking job sites
# using keyword groups you manage in the app. Groups are saved in keywords.json.
# Installed copies are started by Launch.ps1, which also installs updates.
#
# Keywords: a job is kept when its TITLE contains one of a group's keywords.
# A keyword starting with "-" (e.g. -nurse) removes titles containing that word.

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
[System.Windows.Forms.Application]::EnableVisualStyles()

# ---------------------------------------------------------------- employers
# Scopes keep a big employer to the right area. Each scope is one search; its Filters
# are Workday filter names (Facet) plus a pattern for which values to pick (Match).
# Remote = everything that scope finds is remote. LocKeep = only keep these locations.
# FarAway = locations to leave out (too far from Columbus).
$Portals = @(
  @{ Name = 'Ohio State Wexner';      Category = 'Hospital';         Host = 'osu.wd1.myworkdayjobs.com';                 Tenant = 'osu';                 Site = 'OSUCareers';     Scopes = @(@{}) }
  @{ Name = 'OhioHealth';             Category = 'Hospital';         Host = 'ohiohealth.wd5.myworkdayjobs.com';          Tenant = 'ohiohealth';          Site = 'OhioHealthJobs'; Scopes = @(@{})
     FarAway = 'marion|mansfield|shelby|van wert|o.?bleness|athens|southeastern|hardin|cambridge|nelsonville|logan|bucyrus|galion' }
  @{ Name = "Nationwide Children's";  Category = 'Hospital';         Host = 'nationwidechildrens.wd5.myworkdayjobs.com'; Tenant = 'nationwidechildrens'; Site = 'NCHCareers';     Scopes = @(@{})
     FarAway = 'chillicothe|zanesville|lima|marietta|portsmouth|mansfield|athens|toledo|sandusky|cambridge|wheeling|youngstown' }
  @{ Name = 'Mount Carmel / Trinity'; Category = 'Hospital';         Host = 'trinityhealth.wd1.myworkdayjobs.com';       Tenant = 'trinityhealth';       Site = 'Jobs';
     Scopes = @(@{ Filters = @(@{ Facet = 'Location_Region_State_Province'; Match = '^Ohio$' }) })
     FarAway = 'athens|youngstown|toledo|lima|tiffin|springfield|cincinnati|lorain|akron|canton|mercy' }
  @{ Name = 'Cardinal Health';        Category = 'Healthcare';       Host = 'cardinalhealth.wd1.myworkdayjobs.com';      Tenant = 'cardinalhealth';      Site = 'EXT';
     Scopes = @(
       @{ Filters = @(@{ Facet = 'locations'; Match = '^OH-(Columbus|Dublin|Grove City|Ohio-Work)' }) }
       @{ Filters = @(@{ Facet = 'remoteType'; Match = '.' }, @{ Facet = 'Location_Country'; Match = '^United States' }); Remote = $true
          LocKeep = 'nationwide|work from home|remote|^OH-' }
     ) }
  @{ Name = 'CoverMyMeds / McKesson'; Category = 'Healthcare tech';  Host = 'mckesson.wd3.myworkdayjobs.com';            Tenant = 'mckesson';            Site = 'External_Careers'
     Scopes = @(@{ Filters = @(@{ Facet = 'locations'; Match = '^Columbus, OH|^USA, OH, (Columbus|Remote)|^USA, Remote$|Work at Home - Ohio' }) }) }
  @{ Name = 'CareSource';             Category = 'Health insurance'; Host = 'caresource.wd1.myworkdayjobs.com';          Tenant = 'caresource';          Site = 'CareSource'
     Scopes = @(@{ Filters = @(@{ Facet = 'locations'; Match = '^Columbus, OH|^Ohio WFH|^Remote$' }) }) }
  @{ Name = 'Nationwide';             Category = 'Insurance';        Host = 'nationwide.wd1.myworkdayjobs.com';          Tenant = 'nationwide';          Site = 'Nationwide_Career'
     Scopes = @(@{ Filters = @(@{ Facet = 'locations'; Match = '^Ohio - (Columbus|Grandview)|^Ohio-Work from Home|^United States - Remote' }) }) }
  @{ Name = 'Encova Insurance';       Category = 'Insurance';        Host = 'encova.wd1.myworkdayjobs.com';              Tenant = 'encova';              Site = 'Search'
     Scopes = @(@{}); FarAway = 'cleveland' }
  @{ Name = 'Huntington Bank';        Category = 'Banking';          Host = 'huntington.wd12.myworkdayjobs.com';         Tenant = 'huntington';          Site = 'HNBcareers'
     Scopes = @(@{ Filters = @(@{ Facet = 'locations'; Match = '^(Columbus|Gahanna|New Albany|Westerville|Upper Arlington|Whitehall|Canal Winchester|Marysville|Grove City|Dublin|Hilliard), OH|Cols|Central Ohio|^Remote' }) }) }
  # JPMorgan runs on Oracle Cloud, not Workday. Location = which of its locations to search.
  @{ Name = 'JPMorgan Chase';         Category = 'Banking';          Type = 'Oracle'; Host = 'jpmc.fa.oraclecloud.com'; Site = 'CX_1001'
     Scopes = @(@{ Location = '^Columbus, OH' }) }
)

# Starting keyword groups, used only when keywords.json does not exist yet.
$DefaultGroups = @(
  @{ name = 'Technology leadership'; on = $true; keywords = @(
     'application development','development manager','IT manager','technology manager','engineering manager',
     'delivery manager','applications manager','IT director',
     '-nurse','-nursing','-physician','-intern','-student') }
  @{ name = 'Data & reporting'; on = $true; keywords = @(
     'data analyst','business intelligence','reporting','analytics','Power BI','data warehouse','data governance',
     '-scientist','-nurse','-nursing','-physician','-intern','-student') }
  @{ name = 'Project & program'; on = $true; keywords = @(
     'project manager','program manager','scrum master','PMO','implementation manager','change manager',
     '-construction','-nurse','-nursing','-intern','-student') }
  @{ name = 'Business analysis'; on = $true; keywords = @(
     'business analyst','systems analyst','business systems','applications analyst','process improvement','automation',
     '-nurse','-nursing','-physician','-intern','-student') }
  @{ name = 'Tech & IT (broad)'; on = $false; keywords = @(
     'analyst','developer','engineer','data','information technology','IT','systems','application','software','database',
     'Epic','informatics','architect','integration','cybersecurity','SQL',
     '-nurse','-nursing','-RN','-physician','-surgical','-professor','-faculty','-pharmacist','-therapist','-technologist','-student','-intern') }
  @{ name = 'Hospital support'; on = $false; keywords = @(
     'patient transport','transporter','escort','sitter','patient observer','safety companion','patient care assistant',
     'patient care associate','PCA','care aide','courier','unit secretary','unit coordinator','environmental services','EVS',
     'food service','dietary','nutrition aide','sterile processing','patient access','registration','security officer',
     'supply chain','materials','greeter','ambassador','guest services','driver',
     '-manager','-director','-physician','-RN','-registered nurse','-professor','-faculty') }
)

$MaxPagesPerSearch = 2      # 20 jobs per page
$Parallel          = 16     # searches at the same time
# Settings live outside the program folder so updates never touch them.
# Launch.ps1 points JOBFINDER_DATA at %APPDATA%\Job Finder; a copy run directly keeps them beside it.
$DataDir           = if ($env:JOBFINDER_DATA) { $env:JOBFINDER_DATA } else { $PSScriptRoot }
if (-not (Test-Path $DataDir)) { New-Item -ItemType Directory -Force $DataDir | Out-Null }
$SeenFile          = Join-Path $DataDir 'seen-jobs.txt'
$ConfigFile        = Join-Path $DataDir 'keywords.json'
$AppVersion        = try { (Get-Content (Join-Path $PSScriptRoot 'manifest.json') -Raw | ConvertFrom-Json).version } catch { 'dev' }
if (-not $AppVersion) { $AppVersion = 'dev' }

# ---------------------------------------------------------------- config
function Read-Config {
  $cfg = $null
  if (Test-Path $ConfigFile) { try { $cfg = Get-Content $ConfigFile -Raw -Encoding UTF8 | ConvertFrom-Json } catch { $cfg = $null } }
  $groups = @()
  # An empty list is kept (every group was deleted); defaults are only for a missing or unreadable file.
  if ($cfg -and $null -ne $cfg.groups) {
    foreach ($g in @($cfg.groups | Where-Object { $_.name })) {
      $groups += @{ name = [string]$g.name; on = [bool]$g.on
        keywords = @(@($g.keywords) | Where-Object { $_ } | ForEach-Object { if ($_ -is [string]) { $_ } else { [string]$_.text } }) }
    }
  } else {
    foreach ($g in $DefaultGroups) {
      $groups += @{ name = $g.name; on = $g.on; keywords = @($g.keywords) }
    }
  }
  $off = if ($cfg -and $cfg.employersOff) { @($cfg.employersOff) } else { @() }
  return @{ groups = $groups; employersOff = $off }
}

function Write-Config($groups, $employersOff) {
  $obj = [ordered]@{
    groups = [object[]]@($groups | Where-Object { $_ } | ForEach-Object {
      [ordered]@{ name = $_.name; on = $_.on; keywords = [object[]]@($_.keywords) } })
    employersOff = [object[]]@($employersOff)
  }
  try { $obj | ConvertTo-Json -Depth 6 | Set-Content -Path $ConfigFile -Encoding UTF8 } catch {}
}

# ---------------------------------------------------------------- web helpers
# WebClient with UTF-8, so dashes and accents in job titles come through cleanly.
function Invoke-Workday($portal, $facets, $term, $offset, $limit) {
  $url  = "https://$($portal.Host)/wday/cxs/$($portal.Tenant)/$($portal.Site)/jobs"
  $body = @{ appliedFacets = $facets; limit = $limit; offset = $offset; searchText = $term } | ConvertTo-Json -Depth 5 -Compress
  $wc = New-Object System.Net.WebClient
  $wc.Encoding = [System.Text.Encoding]::UTF8
  $wc.Headers['Content-Type'] = 'application/json'; $wc.Headers['Accept'] = 'application/json'
  try { $wc.UploadString($url, $body) | ConvertFrom-Json } finally { $wc.Dispose() }
}

# Oracle Cloud job search address (JPMorgan)
function Get-OracleUrl($hostName, $site, $term, $offset, $limit, $locIds) {
  $q = "finder=findReqs;siteNumber=$site,facetsList=LOCATIONS,limit=$limit,offset=$offset,sortBy=RELEVANCY"
  if ($term)   { $q += ',keyword=' + [uri]::EscapeDataString('"' + $term + '"') }
  if ($locIds) { $q += ',selectedLocationsFacet=' + (@($locIds) -join '%3B') }
  "https://$hostName/hcmRestApi/resources/latest/recruitingCEJobRequisitions?onlyData=true&expand=requisitionList.secondaryLocations&$q"
}
function Get-Json($url) {
  $wc = New-Object System.Net.WebClient; $wc.Encoding = [System.Text.Encoding]::UTF8; $wc.Headers['Accept'] = 'application/json'
  try { $wc.DownloadString($url) | ConvertFrom-Json } finally { $wc.Dispose() }
}
# Where a job (or the whole site) opens in the browser
function Get-JobBase($p) {
  if ($p.Type -eq 'Oracle') { "https://$($p.Host)/hcmUI/CandidateExperience/en/sites/$($p.Site)" } else { "https://$($p.Host)/en-US/$($p.Site)" }
}
function Get-SiteUrl($p) { if ($p.Type -eq 'Oracle') { (Get-JobBase $p) + '/requisitions' } else { "https://$($p.Host)/$($p.Site)" } }

# Find the filter IDs (e.g. "Ohio") a scope needs, from the site's own filter list.
function Resolve-Scope($portal, $scope) {
  $applied = @{}
  if ($portal.Type -eq 'Oracle') {
    if (-not $scope.Location) { return $applied }
    $r = Get-Json (Get-OracleUrl $portal.Host $portal.Site '' 0 1 $null)
    $ids = @($r.items[0].locationsFacet | Where-Object { $_.Name -match $scope.Location } | ForEach-Object { [string]$_.Id })
    if (-not $ids.Count) { throw 'location not found' }
    return @{ Locations = $ids }
  }
  if (-not $scope.Filters) { return $applied }
  $r = Invoke-Workday $portal @{} '' 0 1
  foreach ($flt in $scope.Filters) {
    $ids = New-Object System.Collections.ArrayList
    $walk = {
      param($list, $inside)
      foreach ($f in $list) {
        $here = $inside -or ($f.facetParameter -eq $flt.Facet)
        if ($f.values) { & $walk $f.values $here }
        elseif ($here -and $f.id -and $f.descriptor -match $flt.Match) { [void]$ids.Add($f.id) }
      }
    }
    & $walk $r.facets $false
    if ($ids.Count -eq 0) { throw "filter '$($flt.Facet)' not found" }
    $applied[$flt.Facet] = @($ids)
  }
  return $applied
}

# Runs in the background: one search word on one site, up to N pages.
# Oracle results are reshaped to look like Workday ones (title, externalPath, locationsText, postedOn).
$Worker = {
  param($type, $url, $facets, $term, $maxPages)
  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
  $out = New-Object System.Collections.ArrayList
  try {
    if ($type -eq 'Oracle') {
      for ($p = 0; $p -lt $maxPages; $p++) {
        $u = $url.Replace('{OFFSET}', [string]($p * 25)).Replace('{TERM}', [uri]::EscapeDataString('"' + $term + '"'))
        $wc = New-Object System.Net.WebClient; $wc.Encoding = [System.Text.Encoding]::UTF8; $wc.Headers['Accept'] = 'application/json'
        try { $r = ($wc.DownloadString($u) | ConvertFrom-Json).items[0] } finally { $wc.Dispose() }
        foreach ($j in $r.requisitionList) {
          $days = [int]((Get-Date) - [datetime]$j.PostedDate).TotalDays
          $locs = @($j.PrimaryLocation) + @($j.secondaryLocations | ForEach-Object { $_.Name })
          $show = @($locs | Where-Object { $_ -match 'Columbus' } | Select-Object -First 1); if (-not $show) { $show = $j.PrimaryLocation }
          $show = ($show -replace ', United States$', '')
          [void]$out.Add([pscustomobject]@{ title = $j.Title; externalPath = "/job/$($j.Id)"; timeType = ''
            locationsText = $(if ($locs.Count -gt 1) { "$show +$($locs.Count - 1)" } else { $show })
            postedOn = "Posted $days Days Ago" })
        }
        if (($p + 1) * 25 -ge [int]$r.TotalJobsCount) { break }
      }
      return @{ Jobs = $out; Error = $null }
    }
    for ($p = 0; $p -lt $maxPages; $p++) {
      $body = @{ appliedFacets = $facets; limit = 20; offset = $p * 20; searchText = $term } | ConvertTo-Json -Depth 5 -Compress
      $wc = New-Object System.Net.WebClient
      $wc.Encoding = [System.Text.Encoding]::UTF8
      $wc.Headers['Content-Type'] = 'application/json'; $wc.Headers['Accept'] = 'application/json'
      try { $r = $wc.UploadString($url, $body) | ConvertFrom-Json } finally { $wc.Dispose() }
      foreach ($j in $r.jobPostings) { [void]$out.Add($j) }
      if (($p + 1) * 20 -ge [int]$r.total) { break }
    }
    return @{ Jobs = $out; Error = $null }
  } catch { return @{ Jobs = $out; Error = $_.Exception.Message } }
}

function Get-DaysAgo($posted) {
  if ($posted -match 'Today') { return 0 }
  if ($posted -match 'Yesterday') { return 1 }
  if ($posted -match '(\d+)') { return [int]$Matches[1] }
  return 99
}

# How many days back a job may be posted and still count as new: a week, or back to the last search
# if that is longer ago. $SeenFile is rewritten by every search, so its date is the last search date.
# Stops at 29 because the sites only say "30+ days" beyond that.
function Get-NewDays {
  if (-not (Test-Path $SeenFile)) { return 7 }
  $since = ((Get-Date).Date - (Get-Item $SeenFile).LastWriteTime.Date).Days + 1
  [Math]::Min(29, [Math]::Max(7, $since))
}

# "analyst" matches Analyst, Analysts; short words like "IT" must match as a whole word.
function ConvertTo-TitleRegex($words) {
  $parts = @($words | Where-Object { $_ } | ForEach-Object {
    $e = [regex]::Escape($_.Trim()); if ($_.Trim().Length -le 3) { "\b$e\b" } else { "\b$e" } })
  if ($parts.Count) { '(?i)(' + ($parts -join '|') + ')' } else { $null }
}

# "MARION GENERAL HOSPITAL" -> "Marion General Hospital"
function Format-Place($s) {
  $s = [string]$s
  if ($s -cmatch '^[A-Z0-9 \-&/,.()]+$' -and $s -match '[A-Z]{4}') { $s = (Get-Culture).TextInfo.ToTitleCase($s.ToLower()) }
  return $s
}

# ---------------------------------------------------------------- search engine
# $groups: @( @{ name; include = @(words); exclude = @(words) } )
# $raw: a plain search (no keyword groups); every result the sites return is shown.
function Start-JobSearch($chosenPortals, $groups, $raw) {
  $S.Errors = @{}; $S.Found = @{}; $S.Raw = $raw; $S.OutOfState = 0; $S.OutOfStateList = New-Object System.Collections.ArrayList
  $S.Groups = @($groups | ForEach-Object { @{ Name = $_.name; Inc = (ConvertTo-TitleRegex $_.include); Exc = (ConvertTo-TitleRegex $_.exclude) } } | Where-Object { $_.Inc })
  $S.Seen = @{}; $S.FirstRun = -not (Test-Path $SeenFile); $S.NewDays = Get-NewDays
  if (-not $S.FirstRun) { Get-Content $SeenFile | ForEach-Object { $S.Seen[$_] = $true } }
  $terms = @($groups | ForEach-Object { $_.include }) | Where-Object { $_ } | Sort-Object -Unique
  $pages = $MaxPagesPerSearch
  if ($raw) { $terms = @($raw); $pages = 4 }
  $S.Pool = [runspacefactory]::CreateRunspacePool(1, $Parallel); $S.Pool.Open()
  $S.Tasks = @(); $S.Done = 0
  foreach ($p in $chosenPortals) {
    foreach ($scope in $p.Scopes) {
      try { $facets = Resolve-Scope $p $scope } catch { $S.Errors[$p.Name] = $_.Exception.Message; continue }
      $type = if ($p.Type -eq 'Oracle') { 'Oracle' } else { 'Workday' }
      $url = if ($type -eq 'Oracle') {
        (Get-OracleUrl $p.Host $p.Site 'TERMX' 0 25 $facets.Locations).Replace('offset=0', 'offset={OFFSET}').Replace([uri]::EscapeDataString('"TERMX"'), '{TERM}')
      } else { "https://$($p.Host)/wday/cxs/$($p.Tenant)/$($p.Site)/jobs" }
      foreach ($t in $terms) {
        $ps = [powershell]::Create(); $ps.RunspacePool = $S.Pool
        [void]$ps.AddScript($Worker).AddArgument($type).AddArgument($url).AddArgument($facets).AddArgument($t).AddArgument($pages)
        $S.Tasks += @{ PS = $ps; Handle = $ps.BeginInvoke(); Portal = $p; Scope = $scope; Collected = $false }
      }
    }
  }
}

# Collects finished searches; returns $true when everything is done.
function Receive-JobSearch {
  foreach ($t in $S.Tasks) {
    if ($t.Collected -or -not $t.Handle.IsCompleted) { continue }
    $t.Collected = $true; $S.Done++
    try {
      $res = $t.PS.EndInvoke($t.Handle) | Select-Object -First 1
      if ($res.Error -and -not $res.Jobs.Count) { $S.Errors[$t.Portal.Name] = $res.Error }
      Add-Jobs $t $res.Jobs
    } catch { $S.Errors[$t.Portal.Name] = $_.Exception.Message }
    $t.PS.Dispose()
  }
  if ($S.Done -lt $S.Tasks.Count) { return $false }
  $S.Pool.Close(); $S.Pool.Dispose()
  $all = @($S.Seen.Keys) + @($S.Found.Keys) | Select-Object -Unique
  try { Set-Content -Path $SeenFile -Value $all -Encoding UTF8 } catch {}
  return $true
}

# Jobs that need someone to live, or hold a license, outside Ohio are left out.
# Full state names count anywhere in the title or location. Delaware and Washington are left out of
# that list because both are also Columbus-area places (Delaware, Washington Twp / Court House), and
# two-letter codes only count next to words like "live in", "resident" or "license".
$OtherStates = 'Alabama|Alaska|Arizona|Arkansas|California|Colorado|Connecticut|Florida|Georgia|Hawaii|Idaho|Illinois|Indiana|Iowa|Kansas|Kentucky|Louisiana|Maine|Maryland|Massachusetts|Michigan|Minnesota|Mississippi|Missouri|Montana|Nebraska|Nevada|New Hampshire|New Jersey|New Mexico|New York|North Carolina|North Dakota|Oklahoma|Oregon|Pennsylvania|Rhode Island|South Carolina|South Dakota|Tennessee|Texas|Utah|Vermont|Virginia|West Virginia|Wisconsin|Wyoming|Puerto Rico'
$OtherCodes  = 'AL|AK|AZ|AR|CA|CO|CT|DE|FL|GA|HI|ID|IL|IN|IA|KS|KY|LA|ME|MD|MA|MI|MN|MS|MO|MT|NE|NV|NH|NJ|NM|NY|NC|ND|OK|OR|PA|RI|SC|SD|TN|TX|UT|VT|VA|WA|WV|WI|WY|PR|DC'
$OutOfStateRx = "(?i)\b($OtherStates)\b" +
  "|(?i:\b(live|living|reside|residing|resident|residents|located|based)\s+(in|within)\s+(the\s+state\s+of\s+)?)(?-i:\b($OtherCodes)\b)" +
  "|(?-i:\b($OtherCodes)\b)(?i:\s+(licen[cs]e|licensure|licensed|residents?|residency|only|based)\b)" +
  "|(?i)\b(must|should)\s+(live|reside)\s+in\s+(Washington|Delaware)\s+state\b|\bWashington\s+(state|DC|D\.C\.)\b"
function Test-OutOfState($title, $loc) { "$title | $loc" -cmatch $OutOfStateRx }

function Add-Jobs($task, $jobs) {
  $p = $task.Portal
  foreach ($j in $jobs) {
    if (-not $j.title -or -not $j.externalPath) { continue }
    $key = "$($p.Host)$($j.externalPath)"
    if ($S.Found.ContainsKey($key)) { continue }
    $title = [string]$j.title; $loc = [string]$j.locationsText
    $match = $null
    if ($S.Raw) { $match = $S.Raw }
    else { foreach ($g in $S.Groups) { if ($title -match $g.Inc -and -not ($g.Exc -and $title -match $g.Exc)) { $match = $g.Name; break } } }
    if (-not $match) { continue }
    if ($task.Scope.LocKeep -and $loc -notmatch $task.Scope.LocKeep) { continue }
    if ($p.FarAway -and $loc -match $p.FarAway) { continue }
    if (Test-OutOfState $title $loc) { $S.OutOfState++; [void]$S.OutOfStateList.Add("$($p.Name): $title | $loc"); continue }
    $S.Found[$key] = $true
    $where = "$title $loc"
    $remote = if ($task.Scope.Remote -or $where -match 'remote|work from home|work at home|wfh|virtual|telecommut') { 'Remote' } elseif ($where -match 'hybrid') { 'Hybrid' } else { '' }
    $days = Get-DaysAgo $j.postedOn
    # New = not in an earlier search, and posted recently (no posted date, 99, never counts)
    $new = if (-not $S.FirstRun -and -not $S.Seen.ContainsKey($key) -and $days -le $S.NewDays) { 'NEW' } else { '' }
    $posted = switch ($days) { 0 { 'Today' } 1 { 'Yesterday' } 99 { '' } default { if ($days -ge 30) { '30+ days' } else { "$days days" } } }
    [void]$table.Rows.Add($new, $title, $p.Name, (Format-Place $loc), [string]$j.timeType, $posted, $days, $remote, $match,
      ((Get-JobBase $p) + $j.externalPath))
  }
}

$S = @{ Pool = $null; Tasks = @(); Done = 0; Seen = @{}; Found = @{}; Errors = @{}; Groups = @(); FirstRun = $false; Busy = $false; Raw = $null; ColFilter = @{} }
$table = New-Object System.Data.DataTable
foreach ($c in 'New','Job title','Employer','Location','Hours','Posted','Days','Remote','Group','Url','Rank') {
  $col = $table.Columns.Add($c); if ($c -in 'Days','Rank') { $col.DataType = [int] }
}
if ($env:JOBFINDER_NOGUI) { return }

# ---------------------------------------------------------------- window helpers
Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices;
namespace JF {
  public static class Native {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct TVITEM { public uint mask; public IntPtr hItem; public uint state; public uint stateMask; public IntPtr pszText;
                    public int cchTextMax; public int iImage; public int iSelectedImage; public int cChildren; public IntPtr lParam; }
    [DllImport("uxtheme.dll", CharSet = CharSet.Unicode)] public static extern int SetWindowTheme(IntPtr h, string app, string id);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr SendMessage(IntPtr h, int msg, IntPtr w, string l);
    [DllImport("user32.dll", EntryPoint = "SendMessageW")] static extern IntPtr SendItem(IntPtr h, int msg, IntPtr w, ref TVITEM l);
    // Removes the checkbox from one tree row (TVM_SETITEMW, state image 0)
    public static void HideCheck(IntPtr tree, IntPtr item) {
      TVITEM t = new TVITEM(); t.mask = 0x18; t.hItem = item; t.stateMask = 0xF000; t.state = 0;
      SendItem(tree, 0x113F, IntPtr.Zero, ref t);
    }
  }
}
'@
function Set-Cue($box, $text) { [void][JF.Native]::SendMessage($box.Handle, 0x1501, [IntPtr]1, $text) }

$navy   = [System.Drawing.Color]::FromArgb(28, 37, 58)
$blue   = [System.Drawing.Color]::FromArgb(37, 99, 235)
$blueBg = [System.Drawing.Color]::FromArgb(232, 240, 254)
$green  = [System.Drawing.Color]::FromArgb(22, 128, 80)
$side   = [System.Drawing.Color]::FromArgb(247, 248, 251)
$line   = [System.Drawing.Color]::FromArgb(226, 230, 238)
$muted  = [System.Drawing.Color]::FromArgb(120, 127, 140)
$red    = [System.Drawing.Color]::FromArgb(190, 75, 75)
$hover  = [System.Drawing.Color]::FromArgb(236, 239, 245)
function F($size, $style = 'Regular', $face = 'Segoe UI') { New-Object System.Drawing.Font($face, $size, [System.Drawing.FontStyle]$style) }
$iconFace = if ((New-Object System.Drawing.Text.InstalledFontCollection).Families.Name -contains 'Segoe Fluent Icons') { 'Segoe Fluent Icons' } else { 'Segoe MDL2 Assets' }
$tips = New-Object System.Windows.Forms.ToolTip
function G($code) { [string][char]$code }   # icon glyph

function New-IconButton($glyph, $tip, $back) {
  $b = New-Object System.Windows.Forms.Button
  $b.Text = G $glyph; $b.Font = F 11 'Regular' $iconFace; $b.Size = New-Object System.Drawing.Size(34, 34)
  $b.FlatStyle = 'Flat'; $b.FlatAppearance.BorderSize = 0; $b.FlatAppearance.MouseOverBackColor = $hover
  $b.ForeColor = $muted; $b.BackColor = $back; $b.Cursor = 'Hand'; $b.TabStop = $false
  $tips.SetToolTip($b, $tip); $b
}

# A text field with an icon and a thin border (cleaner than the stock box)
function New-Field($glyph, $width) {
  $p = New-Object System.Windows.Forms.Panel
  $p.Size = New-Object System.Drawing.Size($width, 38); $p.BackColor = 'White'
  $p.Add_Paint({ $pen = New-Object System.Drawing.Pen($line); $_.Graphics.DrawRectangle($pen, 0, 0, $this.Width - 1, $this.Height - 1); $pen.Dispose() })
  $ic = New-Object System.Windows.Forms.Label
  $ic.Text = G $glyph; $ic.Font = F 10.5 'Regular' $iconFace; $ic.ForeColor = $muted; $ic.AutoSize = $false
  $ic.Size = New-Object System.Drawing.Size(34, 36); $ic.Location = New-Object System.Drawing.Point(1, 1); $ic.TextAlign = 'MiddleCenter'
  $tb = New-Object System.Windows.Forms.TextBox
  $tb.BorderStyle = 'None'; $tb.Font = F 10.5; $tb.ForeColor = $navy
  $tb.Location = New-Object System.Drawing.Point(36, 9); $tb.Width = $width - 46
  $p.Controls.AddRange(@($ic, $tb))
  $ic.Add_Click({ $tb.Focus() }.GetNewClosure())
  @{ Panel = $p; Box = $tb }
}

# Toggle chip (Remote / New): one line, sized to its text
function Set-ChipText($c, $text) {
  $c.Text = $text
  $w = [System.Windows.Forms.TextRenderer]::MeasureText($text, $form.Font).Width
  $c.Size = New-Object System.Drawing.Size(($w + 28), 34)
}
function New-Chip($text, $tip) {
  $c = New-Object System.Windows.Forms.CheckBox
  $c.Appearance = 'Button'; $c.AutoSize = $false; $c.TextAlign = 'MiddleCenter'; $c.Enabled = $false
  Set-ChipText $c $text
  $c.FlatStyle = 'Flat'; $c.FlatAppearance.BorderColor = $line; $c.FlatAppearance.CheckedBackColor = $blueBg
  $c.FlatAppearance.MouseOverBackColor = $hover; $c.BackColor = 'White'; $c.ForeColor = $navy; $c.Cursor = 'Hand'; $c.TabStop = $false
  $c.Add_CheckedChanged({ if ($this.Checked) { $this.ForeColor = $blue; $this.FlatAppearance.BorderColor = $blue } else { $this.ForeColor = $navy; $this.FlatAppearance.BorderColor = $line } })
  $tips.SetToolTip($c, $tip); $c
}

# ---------------------------------------------------------------- window
$cfg = Read-Config
$form = New-Object System.Windows.Forms.Form
$form.Text = 'Job Finder'
$icoFile = Join-Path $PSScriptRoot 'JobFinder.ico'
if (Test-Path $icoFile) { try { $form.Icon = New-Object System.Drawing.Icon($icoFile) } catch {} }
$form.ClientSize = New-Object System.Drawing.Size(1200, 720)
$form.MinimumSize = New-Object System.Drawing.Size(940, 520)
$form.StartPosition = 'CenterScreen'; $form.BackColor = 'White'; $form.Font = F 10

# ---- sidebar
$sidebar = New-Object System.Windows.Forms.Panel
$sidebar.Dock = 'Left'; $sidebar.Width = 280; $sidebar.BackColor = $side
$divider = New-Object System.Windows.Forms.Panel
$divider.Dock = 'Left'; $divider.Width = 1; $divider.BackColor = $line

$sideTop = New-Object System.Windows.Forms.Panel
$sideTop.Dock = 'Top'; $sideTop.Height = 92
$title = New-Object System.Windows.Forms.Label
$title.Text = 'Job Finder'; $title.Font = F 15 'Bold'; $title.ForeColor = $navy; $title.AutoSize = $true; $title.Location = New-Object System.Drawing.Point(18, 18)
$kwLabel = New-Object System.Windows.Forms.Label
$kwLabel.Text = 'KEYWORD GROUPS'; $kwLabel.Font = F 7.5 'Bold'; $kwLabel.ForeColor = $muted; $kwLabel.AutoSize = $true; $kwLabel.Location = New-Object System.Drawing.Point(20, 70)
$sideTop.Controls.AddRange(@($title, $kwLabel))

$treeHost = New-Object System.Windows.Forms.Panel
$treeHost.Dock = 'Fill'; $treeHost.Padding = New-Object System.Windows.Forms.Padding(10, 0, 6, 0)
$tree = New-Object System.Windows.Forms.TreeView
$tree.Dock = 'Fill'; $tree.BorderStyle = 'None'; $tree.BackColor = $side; $tree.ForeColor = $navy
$tree.CheckBoxes = $true; $tree.LabelEdit = $true; $tree.ShowLines = $false; $tree.ShowRootLines = $false; $tree.ShowPlusMinus = $false
$tree.DrawMode = 'OwnerDrawText'; $tree.FullRowSelect = $false; $tree.HotTracking = $false
$tree.ItemHeight = 30; $tree.Indent = 22; $tree.Font = F 10 'Bold'; $tree.HideSelection = $false
$treeHost.Controls.Add($tree)

$sideBottom = New-Object System.Windows.Forms.Panel
$sideBottom.Dock = 'Bottom'; $sideBottom.Height = 76
$go = New-Object System.Windows.Forms.Button
$go.Text = 'Search groups'; $go.Font = F 11 'Bold'; $go.Size = New-Object System.Drawing.Size(244, 44); $go.Location = New-Object System.Drawing.Point(18, 14)
$go.FlatStyle = 'Flat'; $go.FlatAppearance.BorderSize = 0; $go.BackColor = $green; $go.ForeColor = 'White'; $go.Cursor = 'Hand'
$sideBottom.Controls.Add($go)
$sidebar.Controls.AddRange(@($treeHost, $sideBottom, $sideTop))

# ---- main area
$main = New-Object System.Windows.Forms.Panel
$main.Dock = 'Fill'; $main.Padding = New-Object System.Windows.Forms.Padding(24, 0, 24, 0)

$bar1 = New-Object System.Windows.Forms.Panel
$bar1.Dock = 'Top'; $bar1.Height = 76
$raw = New-Field 0xE721 340; $raw.Panel.Location = New-Object System.Drawing.Point(0, 20); $rawBox = $raw.Box
$tips.SetToolTip($rawBox, 'Search every site for any words, then press Enter')
# Result filters: narrow the list below; they do not start a search. Hidden until there are results.
$showLbl = New-Object System.Windows.Forms.Label
$showLbl.Text = 'Show'; $showLbl.ForeColor = $muted; $showLbl.AutoSize = $true; $showLbl.Location = New-Object System.Drawing.Point(358, 30); $showLbl.Visible = $false
$remoteOnly = New-Chip 'Remote only' 'Show only remote or hybrid jobs in the list below'; $remoteOnly.Location = New-Object System.Drawing.Point(356, 22)
$newOnly    = New-Chip 'New only' 'Show only recently posted jobs you have not seen before'; $newOnly.Location = New-Object System.Drawing.Point(470, 22)
$btnSources = New-IconButton 0xE774 'Sources' 'White'      # globe
$btnExport  = New-IconButton 0xE896 'Export for Excel' 'White'   # download
$btnSources.Top = 22; $btnExport.Top = 22
$bar1.Controls.AddRange(@($raw.Panel, $showLbl, $remoteOnly, $newOnly, $btnSources, $btnExport))
$remoteOnly.Visible = $false; $newOnly.Visible = $false   # shown once there are results to filter
$bar1.Add_Layout({
  $remoteOnly.Left = $showLbl.Right + 6
  $newOnly.Left = $remoteOnly.Right + 8
  $btnExport.Left = $bar1.ClientSize.Width - $btnExport.Width
  $btnSources.Left = $btnExport.Left - $btnSources.Width - 2
})

$foot = New-Object System.Windows.Forms.Panel
$foot.Dock = 'Bottom'; $foot.Height = 44
$status = New-Object System.Windows.Forms.Label
$status.ForeColor = $muted; $status.AutoSize = $true; $status.Location = New-Object System.Drawing.Point(0, 14)
$progress = New-Object System.Windows.Forms.ProgressBar
$progress.Style = 'Continuous'; $progress.Height = 3; $progress.Dock = 'Top'; $progress.Visible = $false
$foot.Controls.AddRange(@($status, $progress))

$grid = New-Object System.Windows.Forms.DataGridView
$grid.Dock = 'Fill'; $grid.ReadOnly = $true; $grid.AllowUserToAddRows = $false; $grid.AllowUserToDeleteRows = $false
$grid.AllowUserToResizeRows = $false; $grid.SelectionMode = 'FullRowSelect'; $grid.MultiSelect = $false
$grid.RowHeadersVisible = $false; $grid.AutoSizeColumnsMode = 'Fill'; $grid.BackgroundColor = 'White'; $grid.BorderStyle = 'None'
$grid.CellBorderStyle = 'SingleHorizontal'; $grid.GridColor = $line
$grid.EnableHeadersVisualStyles = $false; $grid.ColumnHeadersBorderStyle = 'None'; $grid.ColumnHeadersHeight = 34
$grid.ColumnHeadersHeightSizeMode = 'DisableResizing'
$grid.ColumnHeadersDefaultCellStyle.BackColor = 'White'; $grid.ColumnHeadersDefaultCellStyle.ForeColor = $muted
$grid.ColumnHeadersDefaultCellStyle.Font = F 8.5 'Bold'; $grid.ColumnHeadersDefaultCellStyle.SelectionBackColor = 'White'
$grid.DefaultCellStyle.SelectionBackColor = $blueBg; $grid.DefaultCellStyle.SelectionForeColor = $navy; $grid.DefaultCellStyle.ForeColor = $navy
$grid.RowTemplate.Height = 38; $grid.Cursor = 'Hand'
$view = New-Object System.Data.DataView($table)
$grid.DataSource = $view

$hint = New-Object System.Windows.Forms.Label
$hint.Text = 'Search a keyword group, or type any words above.'
$hint.Font = F 10.5; $hint.ForeColor = $muted; $hint.TextAlign = 'MiddleCenter'; $hint.Dock = 'Fill'; $hint.BackColor = 'White'

$main.Controls.AddRange(@($hint, $grid, $foot, $bar1)); $hint.BringToFront()
$form.Controls.AddRange(@($main, $divider, $sidebar))

$grid.Add_DataBindingComplete({
  foreach ($c in 'Days','Group','Url','Rank') { $grid.Columns[$c].Visible = $false }
  $w = @{ 'Job title' = 340; 'Employer' = 150; 'Location' = 190; 'Hours' = 86; 'Posted' = 92; 'Remote' = 92 }
  foreach ($k in $w.Keys) { $grid.Columns[$k].FillWeight = $w[$k] }
  $c = $grid.Columns['New']; $c.HeaderText = ''; $c.AutoSizeMode = 'None'; $c.Width = 26
  $c.DefaultCellStyle.ForeColor = $green; $c.DefaultCellStyle.SelectionForeColor = $green; $c.DefaultCellStyle.Alignment = 'MiddleCenter'
  foreach ($col in $grid.Columns) { $col.SortMode = 'Programmatic' }
  foreach ($row in $grid.Rows) {
    # raw search: jobs that only mention the words in their description are dimmed
    if ($row.Cells['Rank'].Value -eq 1) { $row.DefaultCellStyle.ForeColor = $muted; $row.Cells['New'].Style.ForeColor = $green; $row.Cells['New'].Style.SelectionForeColor = $green }
    if ($row.Cells['Remote'].Value) { $row.Cells['Remote'].Style.ForeColor = $blue }
  }
})
# NEW shows as a small green dot
$grid.Add_CellFormatting({
  if ($grid.Columns[$_.ColumnIndex].Name -eq 'New' -and $_.Value -eq 'NEW') { $_.Value = [string][char]0x25CF; $_.FormattingApplied = $true }
})

# ---------------------------------------------------------------- keyword tree
# Rows: 'group' (checkbox = on/off), 'kw' (keyword), and two action rows that work like
# "+ Add a task" in Microsoft To Do: 'addkw' at the end of every group, 'addgroup' at the end of the list.
# Hovering a group or keyword shows pencil (rename) and trash (delete) icons on that row.
function Set-KeywordLook($node) {
  $node.NodeFont = F 10
  $node.ForeColor = if ($node.Text.StartsWith('-')) { $red } else { $navy }
}
function New-KeywordNode($text) {
  $n = New-Object System.Windows.Forms.TreeNode($text); $n.Tag = 'kw'; Set-KeywordLook $n; $n
}
function New-AddKeywordRow { $n = New-Object System.Windows.Forms.TreeNode('Add keyword'); $n.Tag = 'addkw'; $n.NodeFont = F 10; $n }
function New-GroupNode($name, $on) {
  $n = New-Object System.Windows.Forms.TreeNode($name); $n.Checked = $on; $n.Tag = 'group'
  [void]$n.Nodes.Add((New-AddKeywordRow)); $n
}
function Get-Keywords($group) { @($group.Nodes | Where-Object { $_.Tag -eq 'kw' }) }
# Keywords first, then "-" exclusions (each kept in the order added); the add row stays last.
function Sort-Keywords($group) {
  $kws = Get-Keywords $group
  $ordered = @($kws | Where-Object { -not $_.Text.StartsWith('-') }) + @($kws | Where-Object { $_.Text.StartsWith('-') })
  for ($i = 0; $i -lt $ordered.Count; $i++) {
    if ($group.Nodes[$i] -ne $ordered[$i]) { $ordered[$i].Remove(); $group.Nodes.Insert($i, $ordered[$i]) }
  }
}
function Get-GroupNodes { @($tree.Nodes | Where-Object { $_.Tag -eq 'group' }) }
function Hide-Checks($group) {
  if (-not $tree.IsHandleCreated) { return }
  if ($group) { foreach ($c in $group.Nodes) { [JF.Native]::HideCheck($tree.Handle, $c.Handle) } }
  foreach ($r in @($tree.Nodes | Where-Object { $_.Tag -eq 'addgroup' })) { [JF.Native]::HideCheck($tree.Handle, $r.Handle) }
}
function Get-Groups {
  @(Get-GroupNodes | ForEach-Object { @{ name = $_.Text; on = $_.Checked; keywords = @(Get-Keywords $_ | ForEach-Object { $_.Text }) } })
}
function Save-Tree { Write-Config (Get-Groups) $S.EmployersOff }

$S.EmployersOff = @($cfg.employersOff)
$tree.BeginUpdate()
foreach ($g in $cfg.groups) {
  $gn = New-GroupNode $g.name $g.on
  foreach ($k in $g.keywords) { [void]$gn.Nodes.Insert($gn.Nodes.Count - 1, (New-KeywordNode $k)) }
  [void]$tree.Nodes.Add($gn)
}
$addGroupRow = New-Object System.Windows.Forms.TreeNode('New group'); $addGroupRow.Tag = 'addgroup'; $addGroupRow.NodeFont = F 10
[void]$tree.Nodes.Add($addGroupRow)
$tree.EndUpdate()

# Smooth redraw while hovering
$tree.GetType().GetProperty('DoubleBuffered', [Reflection.BindingFlags]'NonPublic,Instance').SetValue($tree, $true, $null)

# Where the hover icons sit, measured from the right edge of the tree
function Get-IconZone($x) {
  $right = $tree.ClientSize.Width - 4
  if ($x -ge $right - 26) { 'delete' } elseif ($x -ge $right - 52) { 'rename' } else { $null }
}

$script:iconSmall = F 8 'Regular' $iconFace
$script:iconRow   = F 9.5 'Regular' $iconFace
$script:countFont = F 8.5
$tree.Add_DrawNode({
  $e = $_; $n = $e.Node
  if ($e.Bounds.IsEmpty) { return }
  $rect = New-Object System.Drawing.Rectangle($e.Bounds.X, $e.Bounds.Y, ($tree.ClientSize.Width - $e.Bounds.X - 4), $e.Bounds.Height)
  $isAction = $n.Tag -in 'addkw', 'addgroup'
  $selected = ($e.State -band [System.Windows.Forms.TreeNodeStates]::Selected) -and -not $n.IsEditing -and -not $isAction
  $hovered  = ($S.Hover -eq $n) -and -not $n.IsEditing
  $back = if ($selected) { $blueBg } elseif ($hovered) { $hover } else { $side }
  $b = New-Object System.Drawing.SolidBrush($back); $e.Graphics.FillRectangle($b, $rect); $b.Dispose()
  $flags  = [System.Windows.Forms.TextFormatFlags]'Left, VerticalCenter, SingleLine, EndEllipsis, NoPrefix'
  $flagsR = [System.Windows.Forms.TextFormatFlags]'Right, VerticalCenter, SingleLine, NoPrefix'

  if ($isAction) {
    # "+ Add keyword" / "+ New group" in blue
    $plus = New-Object System.Drawing.Rectangle($rect.X, $rect.Y, 18, $rect.Height)
    [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, (G 0xE710), $script:iconSmall, $plus, $blue, $flags)
    $txt = New-Object System.Drawing.Rectangle(($rect.X + 18), $rect.Y, ($rect.Width - 18), $rect.Height)
    [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, $n.Text, $n.NodeFont, $txt, $blue, $flags)
    return
  }

  $font  = if ($n.NodeFont) { $n.NodeFont } else { $tree.Font }
  $color = if ($n.Tag -eq 'group' -and -not $n.Checked) { $muted } elseif ($n.ForeColor.IsEmpty) { $navy } else { $n.ForeColor }
  $textRect = New-Object System.Drawing.Rectangle($rect.X, $rect.Y, ($rect.Width - 58), $rect.Height)
  [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, $n.Text, $font, $textRect, $color, $flags)

  if ($hovered) {
    $r1 = New-Object System.Drawing.Rectangle(($rect.Right - 52), $rect.Y, 22, $rect.Height)
    $r2 = New-Object System.Drawing.Rectangle(($rect.Right - 26), $rect.Y, 22, $rect.Height)
    [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, (G 0xE70F), $script:iconRow, $r1, $muted, $flagsR)
    [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, (G 0xE74D), $script:iconRow, $r2, $muted, $flagsR)
  } elseif ($n.Tag -eq 'group') {
    $glyph = if ($n.IsExpanded) { 0xE70D } else { 0xE76C }
    $iconRect = New-Object System.Drawing.Rectangle(($rect.Right - 24), $rect.Y, 20, $rect.Height)
    [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, (G $glyph), $script:iconSmall, $iconRect, $muted, $flagsR)
    $countRect = New-Object System.Drawing.Rectangle($rect.X, $rect.Y, ($rect.Width - 30), $rect.Height)
    [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, [string](Get-Keywords $n).Count, $script:countFont, $countRect, $muted, $flagsR)
  }
})

# Hover tracking (whole row, not just the text)
$tree.Add_MouseMove({
  $h = $tree.HitTest($_.X, $_.Y).Node
  if ($h -ne $S.Hover) { $S.Hover = $h; $tree.Invalidate() }
  $tree.Cursor = if ($h -and $h.Tag -in 'addkw', 'addgroup') { 'Hand' } elseif ($h -and (Get-IconZone $_.X)) { 'Hand' } else { 'Default' }
})
$tree.Add_MouseLeave({ $S.Hover = $null; $tree.Invalidate() })

# Clicks: action rows add, icons rename/delete, a group's name opens/closes it. Checkboxes behave as usual.
$tree.Add_MouseUp({
  $hit = $tree.HitTest($_.X, $_.Y); $n = $hit.Node
  if (-not $n -or [string]$hit.Location -eq 'StateImage') { return }
  if ($_.Button -eq 'Right') { if ($n.Tag -in 'group', 'kw') { $tree.SelectedNode = $n }; return }
  if ($_.Button -ne 'Left' -or $n.IsEditing) { return }
  switch ($n.Tag) {
    'addkw'    { Start-NewKeyword $n.Parent; return }
    'addgroup' { Add-Group; return }
  }
  $zone = Get-IconZone $_.X
  $tree.SelectedNode = $n
  if ($zone -eq 'rename') { Invoke-Later @{ Edit = $n }; return }
  if ($zone -eq 'delete') { Remove-Node $n; return }
  if ($n.Tag -eq 'group') { if ($n.IsExpanded) { $n.Collapse() } else { $n.Expand() } }
})
$tree.Add_NodeMouseDoubleClick({ if ($_.Node.Tag -eq 'kw') { Rename-Node $_.Node } })
$tree.Add_AfterCollapse({ $tree.Invalidate() })
$tree.Add_AfterExpand({ Hide-Checks $_.Node; $tree.Invalidate() })
# Only groups have a checkbox: a ticked group is searched with all its keywords.
$tree.Add_AfterCheck({ if ($_.Node.Tag -ne 'group') { $_.Node.Checked = $false; return }; $tree.Invalidate(); Save-Tree })

# ---- editing
# Work that must happen just after an edit box closes (WinForms does not allow it inside the event)
$deferTimer = New-Object System.Windows.Forms.Timer; $deferTimer.Interval = 40
$deferTimer.Add_Tick({
  $deferTimer.Stop(); $job = $S.Next; $S.Next = $null
  if (-not $job) { return }
  if ($job.Drop)  { $job.Drop.Remove(); $tree.Invalidate() }
  if ($job.Sort)  { Sort-Keywords $job.Sort; Hide-Checks $job.Sort; $tree.Invalidate() }
  if ($job.NewIn)  { Start-NewKeyword $job.NewIn }
  if ($job.Edit)   { Rename-Node $job.Edit }
})
function Invoke-Later($job) { $S.Next = $job; $deferTimer.Start() }

function Rename-Node($n) { if ($n -and $n.Tag -in 'group', 'kw') { $tree.SelectedNode = $n; $S.AllowEdit = $true; $n.BeginEdit() } }
# Editing only starts on purpose (pencil, F2, menu, double-click a keyword, add rows), never from a stray click.
$tree.Add_BeforeLabelEdit({ if (-not $S.AllowEdit -or $_.Node.Tag -in 'addkw', 'addgroup') { $_.CancelEdit = $true }; $S.AllowEdit = $false })

# A new, empty keyword row opens for typing. Enter adds it and opens the next; Esc or an empty Enter stops.
function Start-NewKeyword($group) {
  if (-not $group) { return }
  $n = New-KeywordNode ''
  $group.Nodes.Insert((Get-Keywords $group).Count, $n)
  $group.Expand(); Hide-Checks $group
  $S.Pending = $n; $tree.SelectedNode = $n; $n.EnsureVisible()
  $S.AllowEdit = $true; $n.BeginEdit()
}

$tree.Add_AfterLabelEdit({
  $e = $_; $n = $e.Node
  $isNew = ($S.Pending -eq $n); $S.Pending = $null
  if ($null -eq $e.Label -and $isNew -and $n.Tag -eq 'group') { return }   # Esc on a new group keeps its default name
  $text = if ($null -eq $e.Label) { $n.Text } else { $e.Label }
  $e.CancelEdit = $true
  $words = @(($text -split ',') | ForEach-Object { $_.Trim() } | Where-Object { $_ })
  if (-not $isNew) { $words = @($words | Select-Object -First 1) }
  $siblings = if ($n.Parent) { $n.Parent.Nodes } else { $tree.Nodes }
  $taken = @($siblings | Where-Object { $_ -ne $n -and $_.Tag -eq $n.Tag } | ForEach-Object { $_.Text })
  $words = @($words | Where-Object { $taken -notcontains $_ } | Select-Object -Unique)
  if (-not $words.Count) {
    if ($isNew) { Invoke-Later @{ Drop = $n } }   # nothing typed: drop the empty row
    return
  }
  $n.Text = $words[0]
  if ($n.Tag -eq 'kw') {
    Set-KeywordLook $n
    $at = $n.Index
    foreach ($w in ($words | Select-Object -Skip 1)) { $at++; $n.Parent.Nodes.Insert($at, (New-KeywordNode $w)) }
  }
  $tree.Invalidate(); Save-Tree
  $job = @{}
  if ($n.Tag -eq 'kw') { $job.Sort = $n.Parent }
  if ($isNew) { $job.NewIn = $(if ($n.Tag -eq 'kw') { $n.Parent } else { $n }) }   # keep adding
  Invoke-Later $job
})

function Add-Group {
  $name = 'New group'; $i = 2
  while (@(Get-GroupNodes | Where-Object Text -eq $name).Count) { $name = "New group $i"; $i++ }
  $gn = New-GroupNode $name $true
  $tree.Nodes.Insert((Get-GroupNodes).Count, $gn); Hide-Checks $gn; Save-Tree
  $S.Pending = $gn; $tree.SelectedNode = $gn; $S.AllowEdit = $true; $gn.BeginEdit()
}
function Remove-Node($n) {
  if (-not $n -or $n.Tag -notin 'group', 'kw') { return }
  $count = (Get-Keywords $n).Count
  if ($n.Tag -eq 'group' -and $count) {
    $ans = [System.Windows.Forms.MessageBox]::Show("Delete `"$($n.Text)`" and its $count keywords?", 'Delete group', 'YesNo', 'Question')
    if ($ans -ne 'Yes') { return }
  }
  $n.Remove(); $S.Hover = $null; $tree.Invalidate(); Save-Tree
}
function Get-SelectedGroup { $n = $tree.SelectedNode; if ($n -and $n.Tag -in 'kw', 'addkw') { $n.Parent } elseif ($n -and $n.Tag -eq 'group') { $n } else { (Get-GroupNodes | Select-Object -First 1) } }

$tree.Add_KeyDown({
  if ($_.KeyCode -eq 'Delete') { Remove-Node $tree.SelectedNode; $_.Handled = $true }
  elseif ($_.KeyCode -eq 'F2') { Rename-Node $tree.SelectedNode; $_.Handled = $true }
  elseif ($_.KeyCode -eq 'Insert') { Start-NewKeyword (Get-SelectedGroup); $_.Handled = $true }
})

# Right-click menu (same actions, for people who look there first)
$menu = New-Object System.Windows.Forms.ContextMenuStrip
$menu.ShowImageMargin = $false; $menu.Font = F 10
$miAdd    = $menu.Items.Add('Add keyword')
$miRename = $menu.Items.Add('Rename')
$miDelete = $menu.Items.Add('Delete')
[void]$menu.Items.Add('-')
$miGroup  = $menu.Items.Add('New group')
$miAdd.Add_Click({ Start-NewKeyword (Get-SelectedGroup) })
$miRename.Add_Click({ Rename-Node $tree.SelectedNode })
$miDelete.Add_Click({ Remove-Node $tree.SelectedNode })
$miGroup.Add_Click({ Add-Group })
$tree.ContextMenuStrip = $menu
$menu.Add_Opening({
  $has = $tree.SelectedNode -and $tree.SelectedNode.Tag -in 'group', 'kw'
  $miRename.Enabled = $has; $miDelete.Enabled = $has; $miAdd.Enabled = [bool](Get-SelectedGroup)
})
$tips.SetToolTip($tree, '')

# ---------------------------------------------------------------- sources panel
# Lists every job site the app searches; tick to include, arrow to open the site.
$btnSources.Add_Click({
  $d = New-Object System.Windows.Forms.Form
  $d.Text = 'Sources'; $d.FormBorderStyle = 'FixedDialog'; $d.MaximizeBox = $false; $d.MinimizeBox = $false
  $d.StartPosition = 'CenterParent'; $d.BackColor = 'White'; $d.Font = F 10; $d.ShowIcon = $false; $d.ShowInTaskbar = $false
  $rowH = 46; $w = 460
  $d.ClientSize = New-Object System.Drawing.Size($w, (92 + $rowH * $Portals.Count))
  $hdr = New-Object System.Windows.Forms.Label
  $hdr.Text = 'Live job sites searched'; $hdr.Font = F 8.5; $hdr.ForeColor = $muted; $hdr.AutoSize = $true
  $hdr.Location = New-Object System.Drawing.Point(22, 16); $d.Controls.Add($hdr)
  $y = 42; $cbs = @{}
  foreach ($p in $Portals) {
    $cb = New-Object System.Windows.Forms.CheckBox
    $cb.Checked = ($S.EmployersOff -notcontains $p.Name); $cb.AutoSize = $true; $cb.Location = New-Object System.Drawing.Point(24, ($y + 13))
    $nm = New-Object System.Windows.Forms.Label
    $nm.Text = $p.Name; $nm.Font = F 10 'Bold'; $nm.ForeColor = $navy; $nm.AutoSize = $true; $nm.Location = New-Object System.Drawing.Point(46, ($y + 4))
    $sub = New-Object System.Windows.Forms.Label
    $sub.Text = $p.Category; $sub.Font = F 8.5; $sub.ForeColor = $muted; $sub.AutoSize = $true; $sub.Location = New-Object System.Drawing.Point(47, ($y + 24))
    $lnk = New-Object System.Windows.Forms.Label
    $lnk.Text = G 0xE8A7; $lnk.Font = F 10 'Regular' $iconFace; $lnk.ForeColor = $blue; $lnk.Cursor = 'Hand'; $lnk.AutoSize = $true
    $lnk.Location = New-Object System.Drawing.Point(($w - 44), ($y + 13)); $lnk.Tag = (Get-SiteUrl $p)
    $tips.SetToolTip($lnk, 'Open this job site')
    $lnk.Add_Click({ Start-Process $this.Tag })
    $sep = New-Object System.Windows.Forms.Panel
    $sep.BackColor = $line; $sep.Height = 1; $sep.Width = $w - 44; $sep.Location = New-Object System.Drawing.Point(22, ($y + $rowH - 1))
    $nm.Tag = $cb; $nm.Cursor = 'Hand'; $nm.Add_Click({ $this.Tag.Checked = -not $this.Tag.Checked })
    $d.Controls.AddRange(@($cb, $nm, $sub, $lnk, $sep)); $cbs[$p.Name] = $cb; $y += $rowH
  }
  $ok = New-Object System.Windows.Forms.Button; $ok.Text = 'Done'; $ok.DialogResult = 'OK'; $ok.Size = New-Object System.Drawing.Size(96, 34)
  $ok.Location = New-Object System.Drawing.Point(($w - 118), ($y + 12)); $ok.FlatStyle = 'Flat'; $ok.FlatAppearance.BorderSize = 0; $ok.BackColor = $blue; $ok.ForeColor = 'White'
  $ver = New-Object System.Windows.Forms.Label
  $ver.Text = "Job Finder $AppVersion"; $ver.Font = F 8.5; $ver.ForeColor = $muted; $ver.AutoSize = $true
  $ver.Location = New-Object System.Drawing.Point(22, ($y + 21))
  $d.Controls.AddRange(@($ok, $ver)); $d.AcceptButton = $ok
  if ($d.ShowDialog($form) -eq 'OK') {
    $S.EmployersOff = @($cbs.Keys | Where-Object { -not $cbs[$_].Checked })
    Save-Tree
  }
})

# ---------------------------------------------------------------- results behaviour
# Labels the filters with how many jobs each would show, and turns them on only when useful.
function Set-Chips($ready) {
  $r = if ($ready) { @($table.Select("Remote <> ''")).Count } else { $null }
  $n = if ($ready) { @($table.Select("New = 'NEW'")).Count } else { $null }
  foreach ($pair in @(@($remoteOnly, 'Remote only', $r), @($newOnly, 'New only', $n))) {
    $chip, $label, $count = $pair
    Set-ChipText $chip $(if ($null -ne $count) { "$label  $([char]0x00B7)  $count" } else { $label })
    $chip.Enabled = [bool]$count; $chip.Visible = [bool]$ready
    if (-not $chip.Enabled) { $chip.Checked = $false }
  }
  $showLbl.Visible = [bool]$ready
  $tips.SetToolTip($newOnly, $(if ($ready -and $S.FirstRun) { 'New jobs are marked from your next search on' } else { 'Show only recently posted jobs you have not seen before' }))
  $bar1.PerformLayout()
}

function Update-Filter {
  $parts = @()
  if ($remoteOnly.Checked) { $parts += "Remote <> ''" }
  if ($newOnly.Checked)    { $parts += "New = 'NEW'" }
  foreach ($col in $S.ColFilter.Keys) {
    $vals = @($S.ColFilter[$col]); if (-not $vals.Count) { continue }
    $parts += "ISNULL([$col], '') IN (" + (($vals | ForEach-Object { "'" + $_.Replace("'", "''") + "'" }) -join ', ') + ")"
  }
  $view.RowFilter = ($parts -join ' AND ')
  if ($table.Rows.Count -and -not $S.Busy) {
    $what = if ($S.Raw) { " for `"$($S.Raw)`"" } else { '' }
    $status.Text = if ($view.Count -eq $table.Rows.Count) { "$($table.Rows.Count) jobs$what" } else { "$($view.Count) of $($table.Rows.Count) jobs$what" }
    if ($S.Note) { $status.Text += "  ·  $($S.Note)" }
  }
}
$remoteOnly.Add_CheckedChanged({ Update-Filter })
$newOnly.Add_CheckedChanged({ Update-Filter })


# ---------------------------------------------------------------- column headings
# Click a heading to sort (click again to reverse). Employer, Location and Hours open a small
# menu instead, like Excel's filter button: sort, or tick the values to show.
$FilterCols = @('Employer', 'Location', 'Hours')
function Get-SortState {
  if ($view.Sort -match '^\[?([^\],]+?)\]?\s+(ASC|DESC)$') {
    $c = $Matches[1]; if ($c -eq 'Days') { $c = 'Posted' }
    @{ Col = $c; Desc = ($Matches[2] -eq 'DESC') }
  }
}
function Set-Sort($colName, $desc) {
  $key = if ($colName -eq 'Posted') { 'Days' } else { "[$colName]" }
  $view.Sort = "$key $(if ($desc) { 'DESC' } else { 'ASC' })"
  $grid.Invalidate()
}

$colMenu = New-Object System.Windows.Forms.ContextMenuStrip
$colMenu.ShowImageMargin = $false; $colMenu.ShowCheckMargin = $true; $colMenu.Font = F 10
$colMenu.Add_ItemClicked({
  $item = $_.ClickedItem; $col = $S.MenuCol
  $S.KeepOpen = $item.Tag -is [hashtable] -and $item.Tag.Kind -eq 'value'
  switch ($item.Tag.Kind) {
    'asc'  { Set-Sort $col $false }
    'desc' { Set-Sort $col $true }
    'all'  { $S.ColFilter.Remove($col); foreach ($i in $colMenu.Items) { if ($i.Tag.Kind -eq 'value') { $i.Checked = $false } }; $item.Checked = $true; Update-Filter }
    'value' {
      $item.Checked = -not $item.Checked
      $S.ColFilter[$col] = @($colMenu.Items | Where-Object { $_.Tag.Kind -eq 'value' -and $_.Checked } | ForEach-Object { $_.Tag.Value })
      if (-not $S.ColFilter[$col].Count) { $S.ColFilter.Remove($col) }
      ($colMenu.Items | Where-Object { $_.Tag.Kind -eq 'all' }).Checked = -not $S.ColFilter.ContainsKey($col)
      Update-Filter
    }
  }
  $grid.Invalidate()
})
$colMenu.Add_Closing({ if ($_.CloseReason -eq 'ItemClicked' -and $S.KeepOpen) { $_.Cancel = $true }; $S.KeepOpen = $false })

function Show-ColumnMenu($colIndex) {
  $col = $grid.Columns[$colIndex].Name; $S.MenuCol = $col
  $colMenu.Items.Clear()
  $sortAsc  = $colMenu.Items.Add('Sort A to Z'); $sortAsc.Tag  = @{ Kind = 'asc' }
  $sortDesc = $colMenu.Items.Add('Sort Z to A'); $sortDesc.Tag = @{ Kind = 'desc' }
  [void]$colMenu.Items.Add('-')
  $all = $colMenu.Items.Add('Show all'); $all.Tag = @{ Kind = 'all' }; $all.Checked = -not $S.ColFilter.ContainsKey($col)
  [void]$colMenu.Items.Add('-')
  $chosen = @($S.ColFilter[$col])
  $table.Rows | Group-Object { [string]$_[$col] } | Sort-Object { $_.Name -eq '' }, Name | ForEach-Object {
    $label = if ($_.Name) { $_.Name } else { '(not listed)' }
    $i = New-Object System.Windows.Forms.ToolStripMenuItem("$label   ($($_.Count))")
    $i.Tag = @{ Kind = 'value'; Value = $_.Name }; $i.Checked = $chosen -contains $_.Name
    [void]$colMenu.Items.Add($i)
  }
  $colMenu.MaximumSize = New-Object System.Drawing.Size(420, 520)
  $r = $grid.GetCellDisplayRectangle($colIndex, -1, $false)
  $colMenu.Show($grid, (New-Object System.Drawing.Point($r.Left, $r.Bottom)))
}

$grid.Add_ColumnHeaderMouseClick({
  if ($_.Button -ne 'Left' -or -not $table.Rows.Count) { return }
  $name = $grid.Columns[$_.ColumnIndex].Name
  if ($name -eq 'New') { return }
  if ($FilterCols -contains $name) { Show-ColumnMenu $_.ColumnIndex; return }
  $st = Get-SortState
  Set-Sort $name ($st -and $st.Col -eq $name -and -not $st.Desc)
})

# Headings: text, then a small arrow when sorted, a chevron on menu columns, and a blue funnel when filtered.
$script:headIcon = F 7.5 'Regular' $iconFace
$grid.Add_CellPainting({
  $e = $_
  if ($e.RowIndex -ne -1 -or $e.ColumnIndex -lt 0) { return }
  $e.PaintBackground($e.CellBounds, $false)
  $name = $grid.Columns[$e.ColumnIndex].Name
  $b = $e.CellBounds
  $filtered = $S.ColFilter.ContainsKey($name)
  $st = Get-SortState
  $color = if ($filtered) { $blue } else { $muted }
  $flags = [System.Windows.Forms.TextFormatFlags]'Left, VerticalCenter, SingleLine, EndEllipsis, NoPrefix'
  $textW = [System.Windows.Forms.TextRenderer]::MeasureText($e.Graphics, [string]$e.Value, $e.CellStyle.Font, $b.Size, $flags).Width
  $glyph = $null
  if ($filtered) { $glyph = 0xE71C }                                   # funnel
  elseif ($st -and $st.Col -eq $name) { $glyph = if ($st.Desc) { 0xE74B } else { 0xE74A } }   # down / up arrow
  elseif ($FilterCols -contains $name) { $glyph = 0xE70D }             # chevron = has a menu
  $textR = New-Object System.Drawing.Rectangle(($b.X + 6), $b.Y, ($b.Width - $(if ($glyph) { 22 } else { 8 })), $b.Height)
  [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, [string]$e.Value, $e.CellStyle.Font, $textR, $color, $flags)
  if ($glyph) {
    $gx = [Math]::Min($b.X + 6 + $textW + 2, $b.Right - 20)
    $gr = New-Object System.Drawing.Rectangle($gx, $b.Y, 18, $b.Height)
    [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, (G $glyph), $script:headIcon, $gr, $color, $flags)
  }
  $e.Handled = $true
})
$grid.Add_CellMouseEnter({ if ($_.RowIndex -eq -1) { $tips.SetToolTip($grid, $(if ($FilterCols -contains $grid.Columns[$_.ColumnIndex].Name) { 'Sort or filter' } else { 'Click to sort' })) } else { $tips.SetToolTip($grid, '') } })

function Open-Selected { if ($grid.CurrentRow) { Start-Process $grid.CurrentRow.Cells['Url'].Value } }
$grid.Add_CellDoubleClick({ if ($_.RowIndex -ge 0) { Open-Selected } })
$grid.Add_KeyDown({ if ($_.KeyCode -eq 'Enter') { Open-Selected; $_.Handled = $true } })

$btnExport.Add_Click({
  if ($view.Count -eq 0) { return }
  $dlg = New-Object System.Windows.Forms.SaveFileDialog
  $dlg.Filter = 'Excel-ready list (*.csv)|*.csv'
  $dlg.FileName = 'Jobs ' + (Get-Date -Format 'yyyy-MM-dd') + '.csv'
  $dlg.InitialDirectory = [Environment]::GetFolderPath('MyDocuments')
  if ($dlg.ShowDialog() -ne 'OK') { return }
  $view | ForEach-Object {
    [pscustomobject]@{ 'Job title' = $_['Job title']; Employer = $_['Employer']; Location = $_['Location']; Hours = $_['Hours']
      Posted = $_['Posted']; Remote = $_['Remote']; Group = $_['Group']; New = $_['New']; Link = $_['Url'] }
  } | Export-Csv -Path $dlg.FileName -NoTypeInformation -Encoding UTF8
  Start-Process $dlg.FileName
})

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 250

function Start-Search($groups, $rawText) {
  $chosen = @($Portals | Where-Object { $S.EmployersOff -notcontains $_.Name })
  if (-not $chosen) { $hint.Text = 'Turn on at least one source.'; $hint.Visible = $true; return }
  $S.Busy = $true; $S.Note = ''
  $go.Enabled = $false; $go.BackColor = $muted; $rawBox.Enabled = $false
  $hint.Visible = $false; $S.ColFilter = @{}; $table.Rows.Clear(); Set-Chips $false
  $status.Text = 'Connecting'; $form.Refresh()
  Start-JobSearch $chosen $groups $rawText
  $progress.Maximum = [Math]::Max(1, $S.Tasks.Count); $progress.Value = 0; $progress.Visible = $true
  $timer.Start()
}

$go.Add_Click({
  $groups = @(Get-GroupNodes | Where-Object Checked | ForEach-Object {
    $all = @(Get-Keywords $_ | ForEach-Object { $_.Text })
    @{ name = $_.Text; include = @($all | Where-Object { -not $_.StartsWith('-') }); exclude = @($all | Where-Object { $_.StartsWith('-') } | ForEach-Object { $_.Substring(1) }) }
  } | Where-Object { $_.include.Count })
  if (-not $groups) { $hint.Text = 'Tick a keyword group first.'; $hint.Visible = $true; return }
  Start-Search $groups $null
})
$rawBox.Add_KeyDown({
  if ($_.KeyCode -eq 'Enter') { $_.SuppressKeyPress = $true; $q = $rawBox.Text.Trim(); if ($q) { Start-Search @() $q } }
})

$timer.Add_Tick({
  $finished = Receive-JobSearch
  $progress.Value = [Math]::Min($progress.Maximum, $S.Done)
  $status.Text = "Searching  ·  $($table.Rows.Count) found"
  if (-not $finished) { return }
  $timer.Stop(); $progress.Visible = $false; $S.Busy = $false
  $go.Enabled = $true; $go.BackColor = $green; $rawBox.Enabled = $true
  # raw search: jobs whose title contains the words come first
  if ($S.Raw) {
    $words = @($S.Raw -split '\s+' | Where-Object { $_ } | ForEach-Object { [regex]::Escape($_) })
    foreach ($r in $table.Rows) { $r['Rank'] = if (@($words | Where-Object { $r['Job title'] -notmatch $_ }).Count -eq 0) { 0 } else { 1 } }
  } else { foreach ($r in $table.Rows) { $r['Rank'] = 0 } }
  Set-Chips $true
  $notes = @()
  if ($S.OutOfState) { $notes += "$($S.OutOfState) outside Ohio hidden" }
  if ($S.Errors.Count) { $notes += 'Not reached: ' + (($S.Errors.Keys | Sort-Object) -join ', ') }
  $S.Note = $notes -join '  ·  '
  # Hover the footer to see which jobs were left out
  $tips.SetToolTip($status, $(if ($S.OutOfState) { "Left out (need to live or be licensed outside Ohio):`n" + (($S.OutOfStateList | Select-Object -First 15) -join "`n") } else { '' }))
  $view.Sort = 'Rank ASC, Days ASC'
  Update-Filter
  if ($table.Rows.Count -eq 0) { $hint.Text = 'No matches right now.'; $hint.Visible = $true }
})

$form.Add_Shown({
  [void][JF.Native]::SetWindowTheme($tree.Handle, 'Explorer', $null)
  foreach ($g in Get-GroupNodes) { Hide-Checks $g }; Hide-Checks $null
  Set-Cue $rawBox 'Search all jobs'
  if (-not (Test-Path $ConfigFile)) { Save-Tree }
  # Just updated: say so in the footer until the first search
  if ($env:JOBFINDER_UPDATED) {
    $status.Text = "Updated to version $($env:JOBFINDER_UPDATED)" + $(if ($env:JOBFINDER_NOTE) { "  ·  $($env:JOBFINDER_NOTE)" } else { '' })
  }
  $form.Activate()
})
[void]$form.ShowDialog()
