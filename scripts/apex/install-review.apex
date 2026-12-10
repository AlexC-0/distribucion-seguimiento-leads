// Instalar una vez; repetir debe conservar el mismo trabajo comprobado.
Id first=P09_ReviewSchedule.installDaily();
Id repeated=P09_ReviewSchedule.installDaily();
System.assertEquals(first,repeated,'La instalación repetida debe conservar el trabajo.');
System.debug('Revisión diaria programada y verificada '+first);
