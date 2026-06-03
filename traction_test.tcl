#!/usr/bin/env tclsh

# traction_test.tcl - Test harness for NGINX Traction Control Module
# Usage: tclsh traction_test.tcl

package require Tk
package require http

# Configurações
set ::nginx_url "http://localhost"
set ::nginx_port "80"
set ::status_endpoint "/traction/status"
set ::test_endpoint "/api/test"

# Controles
set ::running 0
set ::total_requests 0
set ::total_errors 0
set ::total_blocked 0
set ::active_requests 0
# Limite máximo de requisições simultâneas (pode ser ajustado)
set ::max_active_requests 100

# Cores
set ::normal_color "#2ecc71"
set ::warning_color "#f39c12"
set ::critical_color "#e74c3c"

# Interface
wm title . "Traction Control Test Harness"
wm geometry . "900x700"

# Frame de configuração
frame .config -relief ridge -bd 2 -padx 10 -pady 10
pack .config -fill x -padx 10 -pady 5

# URL
label .config.url_label -text "NGINX URL:"
grid .config.url_label -row 0 -column 0 -sticky w
entry .config.url_entry -textvariable ::nginx_url -width 30
grid .config.url_entry -row 0 -column 1 -padx 5
label .config.port_label -text "Porta:"
grid .config.port_label -row 0 -column 2 -sticky w
entry .config.port_entry -textvariable ::nginx_port -width 6
grid .config.port_entry -row 0 -column 3 -padx 5

# Botões de controle
frame .controls
pack .controls -fill x -padx 10 -pady 5

button .controls.start -text "Iniciar Bombardeio" -command start_bombard -bg $::normal_color
pack .controls.start -side left -padx 5

button .controls.stop -text "Parar" -command stop_bombard -bg $::critical_color -state disabled
pack .controls.stop -side left -padx 5

button .controls.status -text "Ver Status" -command fetch_status
pack .controls.status -side left -padx 5

button .controls.clear -text "Limpar" -command clear_stats
pack .controls.clear -side left -padx 5

# Frame de estatísticas
frame .stats -relief ridge -bd 2 -padx 10 -pady 10
pack .stats -fill x -padx 10 -pady 5

label .stats.label -text "ESTATÍSTICAS DO TESTE" -font {Helvetica 10 bold}
pack .stats.label -pady 5

frame .stats.numbers
pack .stats.numbers -fill x -pady 5

label .stats.numbers.req_label -text "Requisições:"
grid .stats.numbers.req_label -row 0 -column 0 -sticky w
label .stats.numbers.req_val -textvariable ::total_requests -font {Courier 12 bold}
grid .stats.numbers.req_val -row 0 -column 1 -padx 10

label .stats.numbers.err_label -text "Erros (5xx):"
grid .stats.numbers.err_label -row 0 -column 2 -sticky w
label .stats.numbers.err_val -textvariable ::total_errors -font {Courier 12 bold} -fg red
grid .stats.numbers.err_val -row 0 -column 3 -padx 10

label .stats.numbers.block_label -text "Bloqueados (429/503):"
grid .stats.numbers.block_label -row 0 -column 4 -sticky w
label .stats.numbers.block_val -textvariable ::total_blocked -font {Courier 12 bold} -fg orange
grid .stats.numbers.block_val -row 0 -column 5 -padx 10

# Frame de controle de tráfego (tc)
frame .tc -relief ridge -bd 2 -padx 10 -pady 10
pack .tc -fill x -padx 10 -pady 5

label .tc.label -text "CONTROLE DE TRÁFEGO (tc) - SIMULAR DEGRADAÇÃO" -font {Helvetica 10 bold}
pack .tc.label -pady 5

frame .tc.controls
pack .tc.controls -fill x -pady 5

# Delay
label .tc.controls.delay_label -text "Delay (ms):"
grid .tc.controls.delay_label -row 0 -column 0 -sticky w
scale .tc.controls.delay_scale -from 0 -to 500 -orient horizontal -length 200 -variable ::tc_delay -command update_tc
grid .tc.controls.delay_scale -row 0 -column 1 -padx 5
label .tc.controls.delay_val -textvariable ::tc_delay
grid .tc.controls.delay_val -row 0 -column 2

# Loss
label .tc.controls.loss_label -text "Perda (%):"
grid .tc.controls.loss_label -row 0 -column 3 -sticky w -padx 20
scale .tc.controls.loss_scale -from 0 -to 50 -orient horizontal -length 200 -variable ::tc_loss -command update_tc
grid .tc.controls.loss_scale -row 0 -column 4 -padx 5
label .tc.controls.loss_val -textvariable ::tc_loss
grid .tc.controls.loss_val -row 0 -column 5

# Corrupt
label .tc.controls.corrupt_label -text "Corrupção (%):"
grid .tc.controls.corrupt_label -row 1 -column 0 -sticky w -pady 5
scale .tc.controls.corrupt_scale -from 0 -to 20 -orient horizontal -length 200 -variable ::tc_corrupt -command update_tc
grid .tc.controls.corrupt_scale -row 1 -column 1 -padx 5
label .tc.controls.corrupt_val -textvariable ::tc_corrupt
grid .tc.controls.corrupt_val -row 1 -column 2

button .tc.reset -text "Resetar tc" -command reset_tc -bg orange
grid .tc.reset -row 1 -column 4 -columnspan 2 -pady 5

# Frame de status do NGINX
frame .nginx_status -relief ridge -bd 2 -padx 10 -pady 10
pack .nginx_status -fill both -expand 1 -padx 10 -pady 5

label .nginx_status.label -text "STATUS DO TRACTION CONTROL" -font {Helvetica 10 bold}
pack .nginx_status.label -pady 5

text .nginx_status.output -width 80 -height 15 -bg black -fg white -font {Courier 10}
pack .nginx_status.output -fill both -expand 1

scrollbar .nginx_status.scroll -command {.nginx_status.output yview}
pack .nginx_status.scroll -side right -fill y
.nginx_status.output config -yscrollcommand {.nginx_status.scroll set}

# Frame de log
frame .log -relief ridge -bd 2 -padx 10 -pady 10
pack .log -fill both -expand 1 -padx 10 -pady 5

label .log.label -text "LOG" -font {Helvetica 10 bold}
pack .log.label -pady 5

text .log.output -width 80 -height 8 -bg white -fg black -font {Courier 9}
pack .log.output -fill both -expand 1

scrollbar .log.scroll -command {.log.output yview}
pack .log.scroll -side right -fill y
.log.output config -yscrollcommand {.log.scroll set}

# Variáveis tc
set ::tc_delay 0
set ::tc_loss 0
set ::tc_corrupt 0
set ::tc_configured 0

# Funções
proc log msg {
    set timestamp [clock format [clock seconds] -format "%H:%M:%S"]
    .log.output insert end "$timestamp: $msg\n"
    .log.output see end
}

proc update_tc {args} {
    if {$::tc_configured} {
        apply_tc
    }
}

proc apply_tc {} {
    # Limpa configuração existente
    catch {
        exec tc qdisc del dev lo root
    }
    
    if {$::tc_delay == 0 && $::tc_loss == 0 && $::tc_corrupt == 0} {
        set ::tc_configured 0
        log "tc: Configuração removida (tráfego normal)"
        return
    }
    
    set cmd [list tc qdisc add dev lo root netem]

    if {$::tc_delay > 0} {
        lappend cmd delay "${::tc_delay}ms"
    }

    if {$::tc_loss > 0} {
        lappend cmd loss "${::tc_loss}%"
    }

    if {$::tc_corrupt > 0} {
        lappend cmd corrupt "${::tc_corrupt}%"
    }

    catch {
        exec {*}$cmd
    } msg
    # Mark configuration as applied
    set ::tc_configured 1
}

proc reset_tc {} {
    set ::tc_delay 0
    set ::tc_loss 0
    set ::tc_corrupt 0
    
    .tc.controls.delay_scale set 0
    .tc.controls.loss_scale set 0
    .tc.controls.corrupt_scale set 0
    
    apply_tc
}

proc fetch_status {} {
    set url "http://$::nginx_url:$::nginx_port$::status_endpoint"
    
    .nginx_status.output delete 1.0 end
    
    http::geturl $url -timeout 5000 -command [list http_callback $url status]
}

proc http_callback {url token purpose} {
    # Common cleanup
    set cleanup [list http::cleanup $token]
    if {$purpose eq "status"} {
        if {[catch {set data [http::data $token]} err]} {
            log "Falha ao obter status: $err"
        } else {
            .nginx_status.output insert end $data
            log "Status obtido com sucesso"
        }
        .nginx_status.output insert end "\n\n---\n"
        .nginx_status.output insert end "Configuração tc atual: delay=${::tc_delay}ms loss=${::tc_loss}% corrupt=${::tc_corrupt}%\n"
    } elseif {$purpose eq "request"} {
        # Process request response
        # First, handle transport errors
        if {[http::error $token] ne ""} {
            incr ::total_errors
            log "Falha de conexão: [http::error $token]"
            incr ::active_requests -1
        } elseif {[catch {set code [http::ncode $token]} err]} {
            incr ::total_errors
            log "Falha ao obter código HTTP: $err"
            incr ::active_requests -1
        } else {
            if {$code == 200} {
                # success, no log
            } elseif {$code == 429 || $code == 503} {
                incr ::total_blocked
                log "Bloqueado: HTTP $code"
            } elseif {$code >= 500} {
                incr ::total_errors
                log "Erro upstream: HTTP $code"
            } elseif {$code >= 400} {
                log "Cliente error: HTTP $code"
            }
            incr ::active_requests -1
        }
    }
    # Cleanup token
    eval $cleanup
}

proc make_request {} {
    if {!$::running} return
    if {$::active_requests >= $::max_active_requests} {
        # Too many concurrent requests, skip this round
        return
    }
    incr ::active_requests
    incr ::total_requests

    set url "http://$::nginx_url:$::nginx_port$::test_endpoint"

    http::geturl $url -timeout 1000 -command [list http_callback $url request]
    # Schedule next request independently of callback to achieve concurrent load
    if {$::running} {
        after 10 make_request
    }
}

proc start_bombard {} {
    set ::running 1
    .controls.start config -state disabled
    .controls.stop config -state normal
    apply_tc
    log "=== INICIANDO BOMBARDIO (CONCORRENTE) ==="
    # Fire 5 parallel streams
    for {set i 0} {$i < 5} {incr i} {
        make_request
    }
}

proc stop_bombard {} {
    set ::running 0
    .controls.start config -state normal
    .controls.stop config -state disabled
    log "=== PARANDO BOMBARDIO ==="
    log "Total: $::total_requests req, $::total_errors erros, $::total_blocked bloqueados"
}

proc clear_stats {} {
    set ::total_requests 0
    set ::total_errors 0
    set ::total_blocked 0
    .log.output delete 1.0 end
    log "Estatísticas zeradas"
}

# Inicialização
log "Test Harness do Traction Control carregado"
log "Use os controles tc para simular degradação de rede"
log "O tc será aplicado na interface lo (localhost)"

# Verifica se tc está disponível
catch {exec which tc} tc_path
if {$tc_path == ""} {
    log "ALERTA: Comando 'tc' não encontrado. Instale iproute2"
}

# Atualiza status a cada 2 segundos
proc auto_refresh {} {
    fetch_status
    after 2000 auto_refresh
}

after 2000 auto_refresh
