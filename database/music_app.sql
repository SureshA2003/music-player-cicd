
CREATE DATABASE IF NOT EXISTS music_app;

USE music_app;

CREATE TABLE IF NOT EXISTS songs (
    id INT PRIMARY KEY AUTO_INCREMENT,
    title VARCHAR(255) NOT NULL,
    artist VARCHAR(255) NOT NULL,
    src VARCHAR(255) NOT NULL,
    cover VARCHAR(255) NOT NULL
);

INSERT INTO songs(title, artist, src, cover)
VALUES
('Love Story', 'Taylor Swift', 'assets/songs/music/Taylor-Swift-Love-Story.mp3', 'assets/images/images/lover_image.jpg'),
('Red', 'Taylor Swift', 'assets/songs/music/Taylor-Swift-Red.mp3', 'assets/images/images/ethir.jpg'),
('Wildest Dreams', 'Taylor Swift', 'assets/songs/music/Taylor-Swift-Wildest-Dreams.mp3', 'assets/images/images/minelkasl.jpg');
