function Set-WidgetCompletionHook {
  param($Config,[bool]$Enabled,[string]$ProfileDir=[Environment]::GetFolderPath('UserProfile'))
  $hooksFile=Join-Path $ProfileDir '.gemini\config\hooks.json'
  $key='hajimi-niang-completion'
  try {
    $hooks=[ordered]@{}
    if(Test-Path -LiteralPath $hooksFile){
      $previous=Get-Content -LiteralPath $hooksFile -Raw -Encoding UTF8|ConvertFrom-Json
      if($previous -isnot [pscustomobject]){throw 'Invalid Antigravity hooks file.'}
      foreach($prop in $previous.PSObject.Properties){$hooks[$prop.Name]=$prop.Value}
    }
    $command='"'+$Config.nodePath+'" "'+(Join-Path $Config.appDir 'runtime\completion-hook.mjs')+'" "'+$Config.dataDir+'"'
    if($hooks.Contains($key)){
      $owned=@($hooks[$key].Stop).Count-eq 1 -and $hooks[$key].Stop[0].command-eq $command
      if(!$owned){throw 'The Antigravity hook name is occupied by another installation.'}
      if($Enabled){return}
      $hooks.Remove($key)
    }elseif($Enabled){
      $hooks[$key]=@{Stop=@(@{type='command';command=$command;timeout=5})}
    }else{return}
    Write-WidgetSupervisorJson $hooksFile $hooks -Depth 100
  }catch{
    Write-Warning ('Antigravity completion hook: '+$_.Exception.Message)
  }
}
