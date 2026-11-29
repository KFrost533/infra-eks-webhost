param(
    [string]$StateBucket = "tf-kfrost533",
    [string]$StatePrefix = "eks-webhost/youtube",
    [ValidateSet("all", "main", "eks")]
    [string]$Stack = "all",
    [string]$AwsRegion = "ap-southeast-2"
)

$ErrorActionPreference = "Stop"

$repositoryRoot = Split-Path -Parent $PSScriptRoot
$normalizedPrefix = $StatePrefix.Trim("/")
if ([string]::IsNullOrWhiteSpace($normalizedPrefix)) {
    throw "StatePrefix cannot be empty."
}

& aws s3api head-bucket --bucket $StateBucket --region $AwsRegion --no-cli-pager *> $null
if ($LASTEXITCODE -ne 0) {
    throw "The State bucket '$StateBucket' does not exist or is not accessible."
}

$stacks = if ($Stack -eq "all") {
    @("eks", "main")
} else {
    @($Stack)
}

foreach ($currentStack in $stacks) {
    $localState = Join-Path $repositoryRoot "terraform\bootstrap\$currentStack\terraform.tfstate"
    if (-not (Test-Path -LiteralPath $localState -PathType Leaf)) {
        throw "Local State was not found: $localState"
    }

    try {
        $state = Get-Content -LiteralPath $localState -Raw | ConvertFrom-Json
    } catch {
        throw "Local State is not valid JSON: $localState"
    }

    if ($state.version -ne 4 -or $null -eq $state.serial) {
        throw "Local State is not a supported Terraform State file: $localState"
    }

    $stateKey = "$normalizedPrefix/$currentStack/terraform.tfstate"
    $destination = "s3://$StateBucket/$stateKey"

    & aws s3 cp $localState $destination `
        --region $AwsRegion `
        --sse AES256 `
        --only-show-errors
    if ($LASTEXITCODE -ne 0) {
        throw "Failed to upload '$localState' to '$destination'."
    }

    & aws s3api head-object `
        --bucket $StateBucket `
        --key $stateKey `
        --region $AwsRegion `
        --no-cli-pager *> $null
    if ($LASTEXITCODE -ne 0) {
        throw "The uploaded State could not be verified: $destination"
    }

    Write-Host "Uploaded $currentStack State to $destination"
}

Write-Host "State synchronization completed."
