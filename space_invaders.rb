require 'io/console'

# --- CONFIGURACIÓN DE PANTALLA ---
WIDTH = 60
HEIGHT = 24

# --- CLASES DEL JUEGO ---

class Player
  attr_accessor :x, :y
  
  def initialize
    @x = WIDTH / 2
    @y = HEIGHT - 2
  end

  def draw(screen)
    # Dibujamos una pequeña nave usando caracteres
    screen[@y][@x - 1] = '/'
    screen[@y][@x]     = '^'
    screen[@y][@x + 1] = '\\'
  end
end

class Alien
  attr_accessor :x, :y, :alive
  
  def initialize(x, y)
    @x = x
    @y = y
    @alive = true
  end

  def draw(screen, frame)
    return unless @alive
    # Animación simple alternando caracteres según el frame
    screen[@y][@x] = frame % 2 == 0 ? 'M' : 'W'
  end
end

class Laser
  attr_accessor :x, :y, :from_player, :active

  def initialize(x, y, from_player)
    @x = x
    @y = y
    @from_player = from_player
    @active = true
  end

  def update
    @from_player ? @y -= 1 : @y += 1
    @active = false if @y <= 1 || @y >= HEIGHT - 1
  end

  def draw(screen)
    return unless @active
    screen[@y][@x] = @from_player ? '|' : '*'
  end
end

class Game
  def initialize
    @player = Player.new
    @aliens = []
    @lasers = []
    @score = 0
    @game_over = false
    @frame = 0
    @alien_direction = 1
    @alien_speed = 10 # Cuantos frames esperar para mover los aliens
    
    setup_aliens
  end

  def setup_aliens
    3.times do |row|
      8.times do |col|
        @aliens << Alien.new(col * 5 + 10, row * 2 + 3)
      end
    end
  end

  # Captura de teclado no bloqueante nativa de Ruby
  def check_input
    return unless IO.select([$stdin], nil, nil, 0.02)
    char = $stdin.getch
    case char
    when 'a', 'A' # Izquierda
      @player.x -= 2 if @player.x > 2
    when 'd', 'D' # Derecha
      @player.x += 2 if @player.x < WIDTH - 3
    when ' ' # Espacio para disparar
      # Cooldown: máximo 2 láseres del jugador en pantalla
      if @lasers.count(&:from_player) < 2
        @lasers << Laser.new(@player.x, @player.y - 1, true)
      end
    when "\u0003", 'q', 'Q' # Ctrl+C o Q para salir
      exit
    end
  end

  def update
    @frame += 1

    # Actualizar e iterar láseres
    @lasers.each(&:update)
    @lasers.reject! { |l| !l.active }

    # Movimiento de los Aliens (más lento que los láseres)
    if @frame % @alien_speed == 0
      move_down = false
      live_aliens = @aliens.select(&:alive)

      live_aliens.each do |alien|
        if (alien.x >= WIDTH - 3 && @alien_direction == 1) || (alien.x <= 2 && @alien_direction == -1)
          move_down = true
          break
        end
      end

      if move_down
        @alien_direction *= -1
        live_aliens.each { |a| a.y += 1 }
      else
        live_aliens.each { |a| a.x += @alien_direction }
      end
    end

    # Disparos aleatorios de los Aliens
    if rand < 0.03 && @aliens.any?(&:alive)
      shooting_alien = @aliens.select(&:alive).sample
      @lasers << Laser.new(shooting_alien.x, shooting_alien.y + 1, false)
    end

    # --- DETECCIÓN DE COLISIONES ---
    @lasers.each do |laser|
      next unless laser.active

      if laser.from_player
        # Láser golpea Alien
        @aliens.each do |alien|
          if alien.alive && laser.x == alien.x && laser.y == alien.y
            alien.alive = false
            laser.active = false
            @score += 100
            break
          end
        end
      else
        # Láser golpea Jugador
        if (laser.x - @player.x).abs <= 1 && laser.y == @player.y
          @game_over = true
        end
      end
    end

    # Verificar si algún alien llegó abajo
    @aliens.each do |alien|
      @game_over = true if alien.alive && alien.y >= @player.y
    end

    # Condición de Victoria
    if @aliens.none?(&:alive)
      @game_over = true
    end
  end

  def render
    # Crear un buffer de pantalla vacío (matriz de caracteres)
    screen = Array.new(HEIGHT) { Array.new(WIDTH, ' ') }

    # Dibujar bordes de la interfaz
    (0...WIDTH).each { |x| screen[0][x] = '-'; screen[HEIGHT-1][x] = '-' }
    (0...HEIGHT).each { |y| screen[y][0] = '|'; screen[y][WIDTH-1] = '|' }

    # Inyectar entidades en el buffer
    @player.draw(screen)
    @aliens.each { |alien| alien.draw(screen, @frame) }
    @lasers.each { |laser| laser.draw(screen) }

    # Limpiar consola usando secuencias de escape ANSI (\e[H regresa el cursor arriba)
    print "\e[H"

    # Renderizar el buffer en la terminal
    puts " SCORE: #{@score.to_s.ljust(10)} | CONTROLES: A/D (Mover) - ESPACIO (Disparar) - Q (Salir)"
    screen.each { |row| puts row.join }
    
    if @game_over
      print "\e[H"
      puts "\e[J" # Limpia la pantalla completa
      puts "========================================="
      puts "               GAME OVER                 "
      puts "           Tu puntuación: #{@score}      "
      puts "========================================="
      exit
    end
  end

  def run
    # Esconder el cursor de la terminal e inicializar pantalla limpia
    print "\e[?25l\e[2J"
    
    loop do
      check_input
      update
      render
      sleep(0.03) # Controla los FPS del motor (~30 FPS)
    end
  ensure
    # Asegurar que el cursor vuelva a mostrarse si el juego se cierra
    print "\e[?25h"
  end
end

# Ejecutar el juego
Game.new.run
